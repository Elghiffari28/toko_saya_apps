/// ISI dua nilai ini dari Supabase → Project Settings → API (atau tombol "Connect").
///
/// - supabaseUrl     : "Project URL", bentuknya https://xxxxxxxx.supabase.co
/// - supabaseAnonKey : kunci "anon" / "publishable". AMAN ditaruh di aplikasi.
///
/// JANGAN PERNAH memakai kunci "service_role" / "secret" di sini.
const supabaseUrl = 'https://mphtmoeuobdrtpkpqxmq.supabase.co';
const supabaseAnonKey = 'sb_publishable_0av6k6u8LntG_MkmIfkYcw_n0Vodx3Y';

bool get supabaseConfigured =>
    !supabaseUrl.contains('GANTI') && !supabaseAnonKey.contains('GANTI');
