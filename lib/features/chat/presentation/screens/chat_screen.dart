import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/responsive/breakpoints.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/formatters.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/empty_state_view.dart';
import 'package:shilphub/core/widgets/error_state_view.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/models/chat_models.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/repositories/supabase/supabase_chat_repository.dart';

/// Responsive Chat UI: split master-detail pane on desktop/tablet,
/// toggleable conversation list -> thread view on mobile.
/// Connected to Supabase Realtime when authenticated on a live backend.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  String? _selectedId;
  bool _mobileShowThread = false;
  final _messageController = TextEditingController();
  bool _sending = false;
  RealtimeChannel? _activeChannel;
  String? _subscribedConvId;

  @override
  void dispose() {
    _unsubscribeRealtime();
    _messageController.dispose();
    super.dispose();
  }

  void _unsubscribeRealtime() {
    _activeChannel?.unsubscribe();
    _activeChannel = null;
    _subscribedConvId = null;
  }

  void _ensureRealtime(String conversationId) {
    final repo = ref.read(chatRepositoryProvider);
    if (repo is! SupabaseChatRepository) return;
    if (_subscribedConvId == conversationId) return;
    _unsubscribeRealtime();
    _subscribedConvId = conversationId;
    _activeChannel = repo.subscribeToMessages(
      conversationId: conversationId,
      onChange: () {
        if (!mounted) return;
        ref.invalidate(conversationsProvider);
        setState(() {});
      },
    );
    repo.markConversationRead(conversationId);
  }

  Future<void> _sendMessage(String conversationId) async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _sending) return;

    final repo = ref.read(chatRepositoryProvider);
    if (repo is! SupabaseChatRepository) {
      _messageController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Run with config/env.staging.json to send live Realtime messages.',
          ),
        ),
      );
      return;
    }

    setState(() => _sending = true);
    try {
      await repo.sendMessage(conversationId: conversationId, body: text);
      _messageController.clear();
      ref.invalidate(conversationsProvider);
      if (mounted) setState(() {});
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Breakpoints.isMobile(context);
    final isLive = ref.watch(isLiveMarketplaceProvider);
    final authUser = ref.watch(authenticatedProfileProvider);
    final conversationsAsync = ref.watch(conversationsProvider);
    final currentUserId = authUser?.id ?? ref.watch(currentProfileProvider).id;

    return ContentContainer(
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isLive) ...[
            const DemoDataBanner(
              message: 'UI Preview · Sample conversations shown. Run with config/env.staging.json for Supabase Realtime Chat.',
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (isLive && authUser == null)
            Expanded(
              child: Center(
                child: EmptyStateView(
                  icon: Icons.lock_outline_rounded,
                  title: 'Sign in to access private messages',
                  description: 'Conversations are strictly participant-only and enforced by PostgreSQL RLS.',
                  actionLabel: 'Sign In',
                  onAction: () => context.push(RoutePaths.login),
                ),
              ),
            )
          else
            Expanded(
              child: conversationsAsync.when(
                loading: () => const LoadingSkeleton(height: 300),
                error: (e, _) => ErrorStateView(
                  title: 'Could not load conversations',
                  message: '$e',
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(conversationsProvider),
                ),
                data: (conversations) {
                  if (conversations.isEmpty) {
                    return const EmptyStateView(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'No conversations yet',
                      description: 'Message a worker, contractor, supplier, or equipment owner from their listing to start a secure direct chat.',
                    );
                  }

                  final activeId = _selectedId ?? conversations.first.id;
                  final activeConv =
                      conversations
                          .where((c) => c.id == activeId)
                          .firstOrNull ??
                      conversations.first;

                  if (isLive) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _ensureRealtime(activeConv.id);
                    });
                  }

                  if (isMobile) {
                    return _mobileShowThread
                        ? _MessageThread(
                            conversation: activeConv,
                            currentUserId: currentUserId,
                            controller: _messageController,
                            sending: _sending,
                            onSend: () => _sendMessage(activeConv.id),
                            onBack: () =>
                                setState(() => _mobileShowThread = false),
                          )
                        : _ConversationList(
                            conversations: conversations,
                            selectedId: activeConv.id,
                            onSelect: (id) => setState(() {
                              _selectedId = id;
                              _mobileShowThread = true;
                            }),
                          );
                  }

                  return Row(
                    children: [
                      SizedBox(
                        width: 320,
                        child: _ConversationList(
                          conversations: conversations,
                          selectedId: activeConv.id,
                          onSelect: (id) => setState(() => _selectedId = id),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: _MessageThread(
                          conversation: activeConv,
                          currentUserId: currentUserId,
                          controller: _messageController,
                          sending: _sending,
                          onSend: () => _sendMessage(activeConv.id),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ConversationList extends StatelessWidget {
  const _ConversationList({
    required this.conversations,
    required this.selectedId,
    required this.onSelect,
  });

  final List<ConversationModel> conversations;
  final String selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: ListView.separated(
        itemCount: conversations.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final conv = conversations[index];
          final isSelected = conv.id == selectedId;
          return ListTile(
            selected: isSelected,
            shape: const RoundedRectangleBorder(
              borderRadius: AppSpacing.borderRadiusSm,
            ),
            leading: CircleAvatar(
              backgroundColor: AppColors.primaryNavy,
              child: Text(
                conv.peerName.trim().isNotEmpty
                    ? conv.peerName.trim().characters.first.toUpperCase()
                    : 'S',
                style: const TextStyle(
                  color: AppColors.constructionYellow,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            title: Text(
              conv.peerName,
              style: theme.textTheme.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              conv.lastMessage,
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: conv.unreadCount > 0
                ? CircleAvatar(
                    radius: 10,
                    backgroundColor: AppColors.constructionYellow,
                    child: Text(
                      '${conv.unreadCount}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryNavy,
                      ),
                    ),
                  )
                : null,
            onTap: () => onSelect(conv.id),
          );
        },
      ),
    );
  }
}

class _MessageThread extends ConsumerWidget {
  const _MessageThread({
    required this.conversation,
    required this.currentUserId,
    required this.controller,
    required this.sending,
    required this.onSend,
    this.onBack,
  });

  final ConversationModel conversation;
  final String currentUserId;
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final messagesFuture = ref
        .watch(chatRepositoryProvider)
        .getMessages(conversation.id);

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                if (onBack != null)
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: onBack,
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        conversation.peerName,
                        style: theme.textTheme.titleMedium,
                      ),
                      if (conversation.subject != null)
                        Text(
                          conversation.subject!,
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                StatusBadge(
                  label: conversation.peerRole.label,
                  tone: StatusBadgeTone.info,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: FutureBuilder<List<MessageModel>>(
              future: messagesFuture,
              builder: (context, snapshot) {
                final messages = snapshot.data ?? const [];
                if (snapshot.connectionState == ConnectionState.waiting &&
                    messages.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMine = msg.senderId == currentUserId;
                    return Align(
                      alignment: isMine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        constraints: const BoxConstraints(maxWidth: 420),
                        decoration: BoxDecoration(
                          color: isMine
                              ? AppColors.primaryNavy
                              : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: AppSpacing.borderRadiusMd,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              msg.body,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: isMine
                                    ? Colors.white
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              Formatters.time(msg.sentAt),
                              style: TextStyle(
                                fontSize: 10,
                                color: isMine
                                    ? const Color(0xFF94A3B8)
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    onSubmitted: (_) => onSend(),
                    decoration: const InputDecoration(
                      hintText: 'Write a message…',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                IconButton.filled(
                  onPressed: sending ? null : onSend,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.constructionYellow,
                    foregroundColor: AppColors.primaryNavy,
                  ),
                  icon: const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
