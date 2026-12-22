SELECT
    p.name                       AS nome_cliente,
    c.id                         AS id_contrato,
    ct.title                     AS tipo_contrato,
    frt.id                       AS id_fatura,
    frt.title                    AS titulo,
    frt.parcel                   AS parcela,
    frt.company_place_id         AS id_empresa,
    cp.description               AS empresa,
    ba.description               AS banco,
    fn.title                     AS natureza,
    fct.title                    AS tipo_cobranca,
    frt.created::date            AS data_emissao,
    frt.expiration_date          AS data_vencimento,
    frt.original_expiration_date AS data_vencimento_original,
    frt.title_amount             AS valor_titulo,
    frt.title_amount + frt.fine_amount + frt.interest_amount AS valor_total,
    frt.balance + frt.fine_amount + frt.interest_amount      AS saldo,
    c.observation                AS observacoes_contrato
FROM financial_receivable_titles AS frt
JOIN people AS p                            ON p.id = frt.client_id
LEFT JOIN contracts AS c                    ON c.id = frt.contract_id
LEFT JOIN contract_types AS ct              ON ct.id = c.contract_type_id
LEFT JOIN companies_places AS cp            ON cp.id = frt.company_place_id
LEFT JOIN bank_accounts AS ba               ON ba.id = frt.bank_account_id
LEFT JOIN financers_natures AS fn           ON fn.id = frt.financer_nature_id
LEFT JOIN financial_collection_types AS fct ON fct.id = frt.financial_collection_type_id
WHERE frt.p_is_receivable = TRUE
  AND frt.expiration_date >= '2027-01-01'
  AND (c.contract_type_id IS NULL OR c.contract_type_id NOT IN (6, 7, 27, 34))  -- órgãos públicos