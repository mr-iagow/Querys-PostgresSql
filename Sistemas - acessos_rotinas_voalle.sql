/* =====================================================================
   ACESSOS ÀS ROTINAS DO VOALLE: quem abriu, quantas vezes e quando
   Banco: PostgreSQL do Voalle (réplica, credenciais PG_* do .env do ultrabd)
   =====================================================================

   COMO FUNCIONA
   -------------
   Cada vez que um usuário abre uma tela (rotina) no Voalle, o sistema
   grava UMA linha na tabela erp.access_counters, com estas colunas:

     user_id     -> id do usuário (liga com erp.users.id)
     controller  -> nome técnico da tela, ex.: 'BiController@dashboard:financial'
     routine     -> caminho do menu como o usuário vê,
                    ex.: 'Business Intelligence / Painéis Gerenciais / Financeiro'
     created     -> data e hora da abertura

   O histórico começa em 24/11/2020 e a tabela tem cerca de 11,5 milhões
   de linhas, por isso SEMPRE filtre por data (created) para a consulta
   ficar rápida.

   Limitações: o log registra só a ABERTURA da tela. Não registra quanto
   tempo a pessoa ficou nem o que ela filtrou ou exportou. Recarregar a
   página conta como um novo acesso.

   A consulta abaixo agrupa por rotina + usuário e devolve:
   rotina, login, nome, se o usuário está ativo, quantidade de acessos e
   data do último acesso.
   ===================================================================== */

SELECT
    a.routine                                  AS rotina,
    u.login                                    AS usuario_login,
    u.name                                     AS usuario_nome,
    CASE WHEN u.active THEN 'Sim' ELSE 'Não' END AS usuario_ativo,
    COUNT(*)                                   AS qtde_acessos,
    MAX(a.created)                             AS ultimo_acesso
FROM erp.access_counters a
LEFT JOIN erp.users u
       ON u.id = a.user_id                -- LEFT JOIN: mantém o acesso mesmo se o usuário tiver sido apagado

-- ---------------------------------------------------------------------
-- 1) PERÍODO
--    Troque '3 months' por '30 days', '6 months', '1 year' etc.
--    Ou use datas fixas no lugar desta linha:
--      WHERE a.created >= '2026-09-01' AND a.created < '2026-12-01'
-- ---------------------------------------------------------------------
WHERE a.created >= now() - interval '3 months'

-- ---------------------------------------------------------------------
-- 2) QUAIS ROTINAS
--    Abaixo está o filtro dos BI Dashboards (Painéis Gerenciais,
--    Painéis Avançados e Dashboards Padrões / Visão Geral).
--    ILIKE não diferencia maiúsculas de minúsculas, e o % é curinga
--    ("qualquer texto aqui").
--
--    Para outras rotinas, troque o bloco AND (...) por um destes exemplos:
--
--    a) Pelo caminho do menu (o mais fácil, é o texto que aparece no Voalle):
--         AND a.routine ILIKE 'Financeiro / Relatórios /%'      -- todos os relatórios do Financeiro
--         AND a.routine ILIKE '%Dashboard - Faturamento%'      -- qualquer tela com esse nome
--
--    b) Uma rotina exata:
--         AND a.routine = 'Service Desk / Operações / Dashboard - Gerente'
--
--    c) Uma lista de rotinas:
--         AND a.routine IN (
--               'Financeiro / Operações / Dashboard - Operacional',
--               'Financeiro / Operações / Dashboard - Cobrança'
--         )
--
--    d) Pelo nome técnico (útil quando a mesma tela aparece em mais de um menu):
--         AND a.controller ILIKE 'FinancialDashboardController%'
--
--    Não sabe o nome da rotina? Rode a consulta "DESCOBRIR ROTINAS",
--    no fim deste arquivo.
-- ---------------------------------------------------------------------
  AND (
        a.controller ILIKE 'BiController@dashboard%'          -- Business Intelligence / Painéis Gerenciais e Avançados
     OR a.controller ILIKE 'StandardDashboardsController@%'   -- Dashboards / Dashboards Padrões / Visão Geral
  )

-- ---------------------------------------------------------------------
-- 3) (Opcional) UM USUÁRIO ESPECÍFICO: tire o "--" da linha abaixo
-- ---------------------------------------------------------------------
--AND u.login = 'iago@oliveira'

GROUP BY a.routine, u.login, u.name, u.active
ORDER BY a.routine, qtde_acessos DESC;



/* =====================================================================
   DESCOBRIR ROTINAS
   Lista os nomes de rotina que existem no log, com total de acessos,
   usuários distintos e último acesso. Troque a palavra entre os % pelo
   que você procura (ex.: '%Cobrança%', '%Estoque%', '%Relatórios%').
   ===================================================================== */
/*
SELECT
    a.routine,
    a.controller,
    COUNT(*)                  AS acessos,
    COUNT(DISTINCT a.user_id) AS usuarios,
    MAX(a.created)            AS ultimo_acesso
FROM erp.access_counters a
WHERE a.created >= now() - interval '3 months'
  AND a.routine ILIKE '%Dashboard%'
GROUP BY a.routine, a.controller
ORDER BY acessos DESC;
*/



/* =====================================================================
   RESUMO POR ROTINA (sem detalhar usuário)
   Útil para ver quais rotinas ninguém está usando. Mostra quantos acessos
   houve no período e o último acesso no histórico inteiro, então uma
   rotina com 0 acessos ainda aparece com a data em que foi aberta pela
   última vez.
   ===================================================================== */
/*
SELECT
    a.routine                                                            AS rotina,
    COUNT(*) FILTER (WHERE a.created >= now() - interval '3 months')     AS acessos_periodo,
    COUNT(DISTINCT a.user_id)
          FILTER (WHERE a.created >= now() - interval '3 months')        AS usuarios_periodo,
    MAX(a.created)                                                       AS ultimo_acesso_historico
FROM erp.access_counters a
WHERE a.controller ILIKE 'BiController@dashboard%'
   OR a.controller ILIKE 'StandardDashboardsController@%'
GROUP BY a.routine
ORDER BY acessos_periodo DESC;
*/
