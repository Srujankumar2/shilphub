import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/models/chat_models.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';
import 'package:shilphub/repositories/supabase/supabase_marketplace_helpers.dart';

/// Participant-only Realtime Chat repository using atomic conversation RPCs
/// (`get_or_create_direct_conversation`, `mark_conversation_read`).
class SupabaseChatRepository implements ChatRepository {
  SupabaseChatRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ConversationModel>> getConversations() async {
    try {
      final me = _client.auth.currentUser?.id;
      if (me == null) return const [];

      final myMembers = await _client
          .from('conversation_members')
          .select('conversation_id, last_read_at')
          .eq('user_id', me);
      final myRows = (myMembers as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
      if (myRows.isEmpty) return const [];

      final convIds = myRows
          .map((r) => r['conversation_id'] as String)
          .toList();
      final lastReadByConv = <String, DateTime?>{
        for (final r in myRows)
          r['conversation_id'] as String: r['last_read_at'] != null
              ? DateTime.tryParse(r['last_read_at'] as String)
              : null,
      };

      final convData = await _client
          .from('conversations')
          .select('id, subject, updated_at')
          .inFilter('id', convIds)
          .order('updated_at', ascending: false);
      final allMembers = await _client
          .from('conversation_members')
          .select('conversation_id, user_id')
          .inFilter('conversation_id', convIds);
      final allMsgs = await _client
          .from('messages')
          .select('conversation_id, sender_id, body, created_at')
          .inFilter('conversation_id', convIds)
          .isFilter('deleted_at', null)
          .order('created_at', ascending: false);

      final profiles = await fetchPublicProfileMap(_client);
      final msgRows = (allMsgs as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
      final memberRows = (allMembers as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);

      return (convData as List<dynamic>).whereType<Map<String, dynamic>>().map((
        c,
      ) {
        final cid = c['id'] as String;
        final peerMember = memberRows
            .where((m) => m['conversation_id'] == cid && m['user_id'] != me)
            .firstOrNull;
        final peerId = (peerMember?['user_id'] as String?) ?? me;
        final peerProf = profiles[peerId];
        final peerName = (peerProf?['full_name'] as String?) ?? 'ShilpHub User';

        final convMsgs = msgRows
            .where((m) => m['conversation_id'] == cid)
            .toList(growable: false);
        final latest = convMsgs.isNotEmpty ? convMsgs.first : null;
        final lastRead = lastReadByConv[cid];
        final unread = convMsgs.where((m) {
          if (m['sender_id'] == me) return false;
          if (lastRead == null) return true;
          final sentAt = DateTime.tryParse(m['created_at'] as String);
          return sentAt != null && sentAt.isAfter(lastRead);
        }).length;

        return ConversationModel(
          id: cid,
          peerId: peerId,
          peerName: peerName,
          peerRole: UserRole.contractor,
          subject: c['subject'] as String?,
          lastMessage: (latest?['body'] as String?) ?? 'No messages yet',
          lastMessageAt: latest != null
              ? DateTime.parse(latest['created_at'] as String)
              : DateTime.parse(c['updated_at'] as String),
          unreadCount: unread,
        );
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load conversations: $error');
    }
  }

  @override
  Future<List<MessageModel>> getMessages(String conversationId) async {
    try {
      final rows = await _client
          .from('messages')
          .select(
            'id, conversation_id, sender_id, body, created_at, deleted_at',
          )
          .eq('conversation_id', conversationId)
          .isFilter('deleted_at', null)
          .order('created_at', ascending: true);
      return (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(
            (m) => MessageModel(
              id: m['id'] as String,
              conversationId: m['conversation_id'] as String,
              senderId: m['sender_id'] as String,
              body: (m['body'] as String?) ?? '',
              sentAt: DateTime.parse(m['created_at'] as String),
            ),
          )
          .toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<String> getOrCreateDirectConversation({
    required String peerId,
    String? subject,
  }) async {
    try {
      final res = await _client.rpc<dynamic>(
        'get_or_create_direct_conversation',
        params: {'p_peer_id': peerId, 'p_subject': subject},
      );
      return res.toString();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<void> sendMessage({
    required String conversationId,
    required String body,
  }) async {
    final me = _client.auth.currentUser?.id;
    if (me == null) {
      throw const UnauthorizedException('Sign in to send messages.');
    }
    try {
      await _client.from('messages').insert({
        'conversation_id': conversationId,
        'sender_id': me,
        'body': body.trim(),
      });
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<void> markConversationRead(String conversationId) async {
    try {
      await _client.rpc<dynamic>(
        'mark_conversation_read',
        params: {'p_conversation_id': conversationId},
      );
    } on PostgrestException catch (_) {
      // Non-blocking read marker failure.
    }
  }

  /// Subscribes to live message inserts for a single conversation via
  /// Supabase Realtime. Caller must unsubscribe on dispose.
  RealtimeChannel subscribeToMessages({
    required String conversationId,
    required void Function() onChange,
  }) {
    final channel = _client.channel('messages:$conversationId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (_) => onChange(),
        )
        .subscribe();
    return channel;
  }
}
