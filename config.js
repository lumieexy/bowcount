// BowCount settings. Fill these in from your Supabase project:
// Supabase dashboard → Project Settings → API (or Data API).
// The anon / publishable key is safe to put on a public website: the
// database rules in supabase/schema.sql decide what each person can see.
// Leave both empty to run BowCount without accounts (saved on each device only).
window.EIGHTCOUNT_CONFIG = {
  supabaseUrl: "https://xcqrtamlrzvcjodtlzec.supabase.co",      // e.g. "https://abcdefghijklm.supabase.co"
  supabaseAnonKey: "sb_publishable_sBS--1W7OkuvveoKjrFFCg_iRKwlIKD",  // the long "anon" / "publishable" key
  feedbackEmail: ""     // where reviews, ideas and bug reports are emailed: type your email between the quotes
};
