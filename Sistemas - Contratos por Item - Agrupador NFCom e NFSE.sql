/* =====================================================================
   CONTRATOS POR ITEM - AGRUPADOR NFCom OU NFSE (todas as empresas)
   ---------------------------------------------------------------------
   Uma linha por item do contrato (c.amount se repete em cada item: não
   some a coluna valor_contrato).

   Dados fiscais do cliente (aba Fiscal/Contábil de Pessoas): PIS/COFINS/CSLL,
   Retém IR, Tributa no Município, Tributa ISSQN e Prestador responsável pela
   retenção. Atenção: no Voalle os códigos 1/2 são invertidos entre
   PIS/COFINS/CSLL (1 Normal, 2 Reter Sempre) e Retém IR (1 Reter Sempre, 2 Normal).
   Códigos validados em 30/11/2026 pelo efeito real nas NFs dos últimos 12 meses
   (retenção de IR/PIS/COFINS/CSLL e ISS cobrado) e, para "Tributa no Município",
   pelo XML da NFS-e Nacional: 1 = operação tributável (Sim), 2 = não incidência (Não).

   Filtros:
     - status: Normal, Demonstração, Cortesia, Suspenso, Bloqueio Financeiro,
       Bloqueio Administrativo; estágio Aprovado; contrato não excluído
     - todas as empresas (sem filtro de local)
     - só agrupadores com operação:
         "NFCom (Nota Fiscal Fatura de Serviços de Comunicação Eletrônica)"
         "NFSE - Prestação de Serviços"
         "NFSE - Prestação de Serviços de Locação"
       (filtro pelo nome: o NFCom tem dois cadastros com o mesmo nome)
   ===================================================================== */
SELECT
    c.id AS cod_contrato,
    p.name AS cliente,
    CASE WHEN p.type_tx_id = 1 THEN 'CNPJ' ELSE 'CPF' END AS tipo_cliente,
    -- aba Fiscal/Contábil do cadastro da pessoa (mesma tradução da tela Pessoas do UltraBD)
    CASE p.csll_deducted      WHEN 0 THEN 'Sem Retenção' WHEN 1 THEN 'Normal'       WHEN 2 THEN 'Reter Sempre' ELSE 'código ' || p.csll_deducted END AS pis_cofins_csll,
    CASE p.retains_income_tax WHEN 0 THEN 'Sem Retenção' WHEN 1 THEN 'Reter Sempre' WHEN 2 THEN 'Normal'       ELSE 'código ' || p.retains_income_tax END AS retem_ir,
    CASE WHEN p.taxes_municipality = 1 THEN 'Sim' ELSE 'Não' END AS tributa_no_municipio,
    CASE WHEN p.taxes_issqn  THEN 'Sim' ELSE 'Não' END AS tributa_issqn,
    CASE WHEN p.resp_retains THEN 'Sim' ELSE 'Não' END AS prestador_responsavel_retencao,
    pa.city AS cidade,
    pa.neighborhood AS bairro,
    c.amount AS valor_contrato,
    (SELECT cp.description FROM companies_places AS cp WHERE cp.id = c.company_place_id) AS local_contrato,
    (SELECT cp.description FROM companies_places AS cp WHERE cp.id = c.bill_company_place_id) AS local_fatura,
    c.v_status AS status_contrato,
    (SELECT ct.title FROM contract_types AS ct WHERE ct.id = c.contract_type_id) AS tipo_contrato,
    (SELECT fo.title FROM financial_operations AS fo WHERE fo.id = c.operation_id) AS operacao_contrato,
    (SELECT fn.title FROM financers_natures AS fn WHERE fn.id = c.financer_nature_id) AS natureza_contrato,
    (SELECT fct.title FROM financial_collection_types AS fct WHERE fct.id = c.financial_collection_type_id) AS tipo_cobranca,
    foa.title AS operacao_agrupador,
    (SELECT fn.title FROM financers_natures AS fn WHERE fn.id = ag.financer_nature_id) AS natureza_agrupador,
    (SELECT fct.title FROM financial_collection_types AS fct WHERE fct.id = ag.financial_collection_type_id) AS tipo_cobranca_agrupador,
    (SELECT sp.title FROM service_products AS sp WHERE sp.id = aut.service_product_id) AS plano_conexao,
    it.description AS descricao_item
FROM contracts AS c
INNER JOIN people AS p ON p.id = c.client_id
INNER JOIN contract_configuration_billings AS ag ON ag.contract_id = c.id AND ag.deleted = FALSE
INNER JOIN financial_operations AS foa ON foa.id = ag.financial_operation_id
       AND foa.title IN ('NFCom (Nota Fiscal Fatura de Serviços de Comunicação Eletrônica)',
                         'NFSE - Prestação de Serviços',
                         'NFSE - Prestação de Serviços de Locação')
INNER JOIN contract_items AS it ON it.contract_configuration_billing_id = ag.id AND it.deleted = FALSE
-- uma autenticação por contrato (a ativa mais recente): não multiplica as linhas
LEFT JOIN LATERAL (
    SELECT ac.service_product_id
    FROM authentication_contracts AS ac
    WHERE ac.contract_id = c.id AND ac.active
    ORDER BY ac.id DESC
    LIMIT 1
) AS aut ON TRUE
LEFT JOIN people_addresses AS pa ON pa.id = c.people_address_id
WHERE c.v_status IN ('Normal', 'Demonstração', 'Cortesia', 'Suspenso', 'Bloqueio Financeiro', 'Bloqueio Administrativo')
  AND c.v_stage = 'Aprovado'
  AND c.deleted = FALSE
ORDER BY c.id, it.id
