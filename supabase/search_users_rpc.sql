-- Run this in your Supabase SQL Editor so Partner App can search registered users by name or email
-- (bypasses public.users RLS safely for read-only id/name/email lookup).

CREATE OR REPLACE FUNCTION public.search_users(p_query text)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_q text := trim(COALESCE(p_query, ''));
BEGIN
    IF length(v_q) < 2 THEN
        RETURN '[]'::json;
    END IF;

    RETURN COALESCE(
        (
            SELECT json_agg(row_to_json(u))
            FROM (
                SELECT id, name, email
                FROM public.users
                WHERE name ILIKE '%' || v_q || '%'
                   OR email ILIKE '%' || v_q || '%'
                ORDER BY name NULLS LAST
                LIMIT 8
            ) u
        ),
        '[]'::json
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.search_users(text) TO anon, authenticated, service_role;
