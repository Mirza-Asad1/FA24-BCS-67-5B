ALTER TABLE public.students
  ADD COLUMN IF NOT EXISTS gender text,
  ADD COLUMN IF NOT EXISTS photo_path text,
  ADD COLUMN IF NOT EXISTS photo_mime_type text;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'students_gender_allowed'
      AND conrelid = 'public.students'::regclass
  ) THEN
    ALTER TABLE public.students
      ADD CONSTRAINT students_gender_allowed
      CHECK (
        gender IS NULL OR gender IN (
          'Female',
          'Male',
          'Non-binary',
          'Other',
          'Prefer not to say'
        )
      );
  END IF;
END;
$$;

ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.students TO authenticated;

DO $$
DECLARE
  existing_policy record;
BEGIN
  FOR existing_policy IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'students'
  LOOP
    EXECUTE format(
      'DROP POLICY %I ON public.students',
      existing_policy.policyname
    );
  END LOOP;
END;
$$;

DROP POLICY IF EXISTS "Authenticated users manage student records"
  ON public.students;
CREATE POLICY "Authenticated users manage student records"
  ON public.students
  FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

INSERT INTO storage.buckets (id, name, public)
VALUES ('student-photos', 'student-photos', false)
ON CONFLICT (id) DO UPDATE SET public = false;

DROP POLICY IF EXISTS "Authenticated users read student photos"
  ON storage.objects;
CREATE POLICY "Authenticated users read student photos"
  ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'student-photos'
    AND (storage.foldername(name))[1] = 'students'
  );

DROP POLICY IF EXISTS "Authenticated users upload student photos"
  ON storage.objects;
CREATE POLICY "Authenticated users upload student photos"
  ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'student-photos'
    AND (storage.foldername(name))[1] = 'students'
  );

DROP POLICY IF EXISTS "Authenticated users update student photos"
  ON storage.objects;
CREATE POLICY "Authenticated users update student photos"
  ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'student-photos'
    AND (storage.foldername(name))[1] = 'students'
  )
  WITH CHECK (
    bucket_id = 'student-photos'
    AND (storage.foldername(name))[1] = 'students'
  );

DROP POLICY IF EXISTS "Authenticated users delete student photos"
  ON storage.objects;
CREATE POLICY "Authenticated users delete student photos"
  ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'student-photos'
    AND (storage.foldername(name))[1] = 'students'
  );
