-- Migration 011: Marketplace image storage
-- Material and equipment image buckets.

BEGIN;

INSERT INTO storage.buckets (
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
)
VALUES
(
    'material-images',
    'material-images',
    true,
    5242880,
    ARRAY['image/jpeg', 'image/png', 'image/webp']
),
(
    'equipment-images',
    'equipment-images',
    true,
    5242880,
    ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Suppliers can manage images in their own material folder.

CREATE POLICY "Suppliers manage own material images"
ON storage.objects
FOR ALL
TO authenticated
USING (
    bucket_id = 'material-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
    AND public.is_active_account()
    AND public.has_role(auth.uid(), 'supplier')
)
WITH CHECK (
    bucket_id = 'material-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
    AND public.is_active_account()
    AND public.has_role(auth.uid(), 'supplier')
);

-- Equipment owners can manage images in their own folder.

CREATE POLICY "Owners manage own equipment images"
ON storage.objects
FOR ALL
TO authenticated
USING (
    bucket_id = 'equipment-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
    AND public.is_active_account()
    AND public.has_role(auth.uid(), 'equipment_owner')
)
WITH CHECK (
    bucket_id = 'equipment-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
    AND public.is_active_account()
    AND public.has_role(auth.uid(), 'equipment_owner')
);

COMMIT;
