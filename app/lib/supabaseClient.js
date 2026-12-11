// Kaizen Capital Group — Supabase browser client.
//
// Reads the KAIZEN project's env vars. Until they're set (i.e. until the
// Kaizen Supabase project under support@kaizencapitalgrp.com is connected and
// its keys are added to the Kaizen Vercel project), `supabase` is null and the
// app falls back to its existing behaviour, so production never breaks.
//
// NEVER point these at the KairosX project.
import { createClient } from "@supabase/supabase-js";

const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;

export const supabase = url && anonKey ? createClient(url, anonKey) : null;
export const supabaseReady = Boolean(supabase);
