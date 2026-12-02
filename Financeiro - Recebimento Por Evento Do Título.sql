WITH occ AS MATERIALIZED (
    -- ocorrências de recebimento do período
    SELECT frto.id,
           frto.financial_receivable_title_id AS titulo_id,
           frto.created,
           REPLACE(REPLACE(SUBSTRING(frto.description FROM 'R\$\s*([0-9.,]+)'), '.', ''), ',', '.')::numeric AS valor_desc
    FROM financial_receivable_title_occurrences AS frto
    JOIN financial_receivable_titles AS fat ON fat.id = frto.financial_receivable_title_id
    WHERE frto.id >= 37400000
      AND frto.financial_title_occurrence_type_id = 26
      AND frto.created >= '2026-11-20'
      AND frto.created <  '2026-11-24'
      AND fat.title ILIKE '%FAT%'
),
par AS MATERIALIZED (
    -- uma baixa por ocorrência: mesmo valor da descrição e, no empate, a criada mais perto do evento
    SELECT DISTINCT ON (o.id) o.id AS occ_id, r.id AS receipt_id
    FROM occ o
    JOIN financial_receipt_titles r
      ON r.financial_receivable_title_id = o.titulo_id
     AND r.deleted = FALSE
    ORDER BY o.id,
             CASE WHEN r.amount = o.valor_desc THEN 0 ELSE 1 END,
             ABS(EXTRACT(EPOCH FROM (r.created - o.created)))
),
fin AS MATERIALIZED (
    -- taxas Finee somadas por título, só dos títulos do período
    SELECT f.financial_receivable_title_id, SUM(f.amount) AS amount
    FROM financial_integrations_fees f
    WHERE f.financial_receivable_title_id IN (SELECT titulo_id FROM occ)
    GROUP BY f.financial_receivable_title_id
)
SELECT
    fat.title AS fatura,
    tt.name AS tipo_cliente,
    COALESCE(notas.client_name, pe.name) AS nome,
    COALESCE(notas.client_neighborhood, pe.neighborhood) AS bairro,
    COALESCE(notas.client_city, pe.city) AS cidade,
    fn.title AS natureza_financeira,
    fat.expiration_date AS vencimento,
    TO_CHAR(fat.competence, 'MM-YYYY') AS competencia,
    CASE WHEN fatr.finished = TRUE THEN 'SIM' ELSE 'NAO' END AS baixado,
    fatr.amount AS valor_original,
    fatr.fine_amount AS multa,
    fatr.increase_amount AS juros,
    fatr.discount_value AS desconto,
    ((fatr.amount + fatr.fine_amount + fatr.increase_amount) - fatr.discount_value) AS total_recebido,
    fatr.bank_tax_amount AS tarifa_bancaria,
    fin.amount AS tarifa_bancaria_finee,
    fatr.credit_card_tax AS taxa_cartao,
    frto.created AS data_evento_recebimento,
    fatr.receipt_date AS data_recebimento_sistema,
    vu.name AS usuario_responsavel,
    ct.title AS tipo_contrato,
    fccc.title AS tipo_cobranca_contrato,
    comp_fat.description AS local_fatura,
    comp_rec.description AS local_recebimento,
    pf.title AS forma_pagamento,
    fo_contrato.title AS operacao_contrato,
    fo_titulo.title AS operacao_titulo,
    c.amount AS valor_contrato,
    bacc.description AS conta_liquidacao,
    fatr.complement AS complemento,
    CASE WHEN frto.description ILIKE 'Concilia%' THEN 'CONCILIACAO' ELSE 'RECEBIMENTO' END AS tipo_evento

FROM par
JOIN financial_receivable_title_occurrences AS frto ON frto.id = par.occ_id
JOIN financial_receivable_titles AS fat ON fat.id = frto.financial_receivable_title_id
JOIN financial_receipt_titles AS fatr ON fatr.id = par.receipt_id
LEFT JOIN fin ON fin.financial_receivable_title_id = fat.id
LEFT JOIN contracts AS c ON c.id = fat.contract_id
LEFT JOIN contract_types AS ct ON ct.id = c.contract_type_id
LEFT JOIN financial_collection_types AS fccc ON fccc.id = c.financial_collection_type_id
LEFT JOIN invoice_notes AS notas ON notas.id = fat.invoice_note_id
LEFT JOIN people AS pe ON pe.id = fat.client_id
LEFT JOIN tx_types AS tt ON tt.id = pe.type_tx_id
LEFT JOIN financers_natures AS fn ON fn.id = fat.financer_nature_id
LEFT JOIN v_users AS vu ON vu.id = fatr.created_by
LEFT JOIN companies_places AS comp_fat ON comp_fat.id = fat.company_place_id
LEFT JOIN companies_places AS comp_rec ON comp_rec.id = fatr.company_place_id
LEFT JOIN payment_forms AS pf ON pf.id = fatr.payment_form_id
LEFT JOIN financial_operations AS fo_contrato ON fo_contrato.id = c.operation_id
LEFT JOIN financial_operations AS fo_titulo ON fo_titulo.id = fat.financial_operation_id
LEFT JOIN bank_accounts AS bacc ON bacc.id = fatr.bank_account_id

ORDER BY frto.id;