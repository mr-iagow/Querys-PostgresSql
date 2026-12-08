SELECT --DISTINCT ON (ct.id)
ct.contract_number AS numero_contrato,
p.name AS nome_cliente,
COALESCE(sp.servicos, (
    SELECT string_agg(sp2.title, ' + ' ORDER BY f.id)
    FROM contracts f
    JOIN contract_items ci2 ON ci2.contract_id = f.id AND ci2.deleted = false
    JOIN service_products sp2 ON sp2.id = ci2.service_product_id
    WHERE f.parent_id = ct.id
)) AS plano,
ct.amount AS valor_plano,
ct.v_status AS status_contrato,
ct.v_stage AS estagio_contrato,
ct.parent_id AS contrato_agrupador,

t.title AS fatura,
t.issue_date AS emissao_fatura,
t.expiration_date AS vencimento_fatura,
t.title_amount AS valor_fatura,
t.balance AS valor_em_aberto,
CASE
    WHEN ct.parent_id IS NOT NULL THEN 'faturado no agrupador ' || ct.parent_id::text
    WHEN t.id IS NULL THEN 'sem fatura em aberto'
    WHEN t.expiration_date < CURRENT_DATE THEN 'vencida'
    ELSE 'a vencer'
END AS situacao_fatura,
CASE WHEN t.expiration_date < CURRENT_DATE
     THEN CURRENT_DATE - t.expiration_date END AS dias_em_atraso

FROM contracts AS ct
JOIN people AS p ON p.id = ct.client_id
LEFT JOIN LATERAL (
    SELECT string_agg(s.title, ' + ' ORDER BY ci.id) AS servicos
    FROM contract_items ci
    JOIN service_products s ON s.id = ci.service_product_id
    WHERE ci.contract_id = ct.id AND ci.deleted = false
) sp ON true
LEFT JOIN financial_receivable_titles AS t
       ON t.contract_id = ct.id
      AND t.title LIKE '%FAT%'        -- só a fatura (as partes dela repetem o valor)
      AND t.deleted = false           -- sem excluídas
      AND t.renegotiated = false      -- renegociada foi substituída por novas faturas
      AND t.balance > 0               -- só com saldo em aberto

WHERE ct.v_status != 'Cancelado'
  AND ct.contract_type_id IN (8, 9)
  AND ct.id NOT IN (175533)
  AND ct.deleted = false

ORDER BY p.name, ct.contract_number, t.expiration_date