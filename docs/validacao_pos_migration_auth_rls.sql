-- Validacao pos-migration: 20260401_001_auth_trigger_profile_sync.sql
-- Objetivo: confirmar trigger, vinculo auth_user_id e leitura de cargo para RLS.

-- 1) Sanidade de estrutura
SELECT column_name, data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'usuarios'
  AND column_name IN ('id_usuario', 'auth_user_id', 'usuario', 'cargo', 'email', 'is_ativo')
ORDER BY column_name;

-- 2) Trigger criado em auth.users
SELECT tgname AS trigger_name,
       tgrelid::regclass AS table_name,
       tgenabled AS enabled
FROM pg_trigger
WHERE tgname = 'trg_auth_users_sync_public_usuarios';

-- 3) Funcao do trigger existe
SELECT n.nspname AS schema_name,
       p.proname AS function_name
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname = 'fn_sync_usuario_auth_trigger';

-- 4) Backfill por e-mail funcionou
SELECT COUNT(*) AS usuarios_com_auth_user_id
FROM public.usuarios
WHERE auth_user_id IS NOT NULL;

-- 5) Duplicidades problematicas (deve retornar 0)
SELECT COUNT(*) AS duplicidade_auth_user_id
FROM (
  SELECT auth_user_id
  FROM public.usuarios
  WHERE auth_user_id IS NOT NULL
  GROUP BY auth_user_id
  HAVING COUNT(*) > 1
) t;

-- 6) Conferir usuario recem-criado no Auth e no perfil publico
-- Troque pelo e-mail do teste limpo, exemplo: andremaster@seudominio.com
SELECT id, email, created_at
FROM auth.users
WHERE LOWER(email) = LOWER('SEU_EMAIL_AQUI')
ORDER BY created_at DESC
LIMIT 1;

SELECT id_usuario, auth_user_id, usuario, nome_completo, cargo, id_loja, email, is_ativo, criado_em, atualizado_em
FROM public.usuarios
WHERE LOWER(email) = LOWER('SEU_EMAIL_AQUI')
ORDER BY criado_em DESC
LIMIT 1;

-- 7) Diagnostico de lockout de SUPER_ADMIN
SELECT id_usuario, auth_user_id, usuario, cargo, is_ativo
FROM public.usuarios
WHERE cargo = 'SUPER_ADMIN'
ORDER BY atualizado_em DESC
LIMIT 20;

-- 8) Teste de leitura das funcoes de contexto (rode logado no app e chame via RPC se quiser)
-- SELECT public.fn_cargo_atual();
-- SELECT public.fn_id_loja_atual();
-- SELECT public.fn_is_super_admin();

-- 9) Consulta de suporte para problema de loja nao salvar
-- Verifica se existe policy em public.lojas
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename = 'lojas'
ORDER BY policyname;
