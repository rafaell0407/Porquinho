-- T18 — Performance Advisor "Auth RLS Initialization Plan".
-- Troca auth.uid() por (select auth.uid()) nas políticas de leitura
-- porquinho_read_own, para o Postgres avaliar uma vez por consulta e não por
-- linha. A regra é a mesma: o usuário só lê o que tem owner_id igual ao seu.
-- Sem mudança de tabela, coluna, função ou permissão.
DO $$
DECLARE
    pol record;
    total integer := 0;
BEGIN
    FOR pol IN
        SELECT schemaname, tablename
          FROM pg_policies
         WHERE schemaname = 'public'
           AND policyname = 'porquinho_read_own'
    LOOP
        EXECUTE format('DROP POLICY porquinho_read_own ON %I.%I', pol.schemaname, pol.tablename);
        EXECUTE format(
            'CREATE POLICY porquinho_read_own ON %I.%I FOR SELECT TO authenticated '
            'USING ((select auth.uid()) IS NOT NULL AND owner_id = (select auth.uid()))',
            pol.schemaname, pol.tablename);
        total := total + 1;
    END LOOP;
    IF total <> 23 THEN
        RAISE EXCEPTION 'esperava 23 políticas porquinho_read_own, encontrei %', total;
    END IF;
END $$;
