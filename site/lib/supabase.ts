import { createClient } from "@supabase/supabase-js";

// Public project URL and publishable key (access is enforced by row-level security in Postgres).
export const supabase = createClient(
  process.env.NEXT_PUBLIC_SUPABASE_URL ?? "https://wdvwhtidcwanttvasaav.supabase.co",
  process.env.NEXT_PUBLIC_SUPABASE_KEY ?? "sb_publishable_SnI8DimvIwiCoW918IP1DA_oH8gSLNF",
);
