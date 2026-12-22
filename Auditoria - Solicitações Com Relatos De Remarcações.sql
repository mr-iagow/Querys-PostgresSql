WITH relatos AS (
    SELECT
        r.id AS relato_id,
        r.assignment_id,
        r.created AS data_relato,
        r.person_id AS autor_relato_id,
        r.description,
        regexp_match(r.description, 'Status alterado de <b>([^<]*)</b> para <b>([^<]*)</b>') AS st
    FROM reports AS r
    WHERE r.created >= DATE '2026-12-21'
      AND r.created <  DATE '2026-12-21' + 1
      AND r.description LIKE '%Status alterado de%'
)
SELECT
    ai.protocol AS protocolo,
    p.id AS cod_pessoa,
    p.name AS nome_cliente,
    p.cell_phone_1 AS celular_1,
    p.cell_phone_2 AS celular_2,
    p.phone AS telefone,
    cc.contract_number AS numero_contrato,
    pa.city AS cidade,
    pa.neighborhood AS bairro,
    pa.latitude,
    pa.longitude,
    itt.title AS tipo_solicitacao,
    ins.title AS status_atual,
    a.created AS data_abertura,
    a.final_date AS data_prazo,
    a.conclusion_date AS data_encerramento,
    pp2.name AS responsavel,
    SPLIT_PART(SPLIT_PART(ai.beginning_checklist, '"value":"', 3), '"', 1) AS tecnico_original,
    SPLIT_PART(SPLIT_PART(ai.beginning_checklist, '"value":"', 2), '"', 1) AS protocolo_original,
    cat.title AS cat_1,
    t.title AS equipe_solicitacao,
    CASE WHEN a.reopen = 1 THEN 'sim' ELSE 'não' END AS solicitacao_possui_alguma_reabertura,
    rel.relato_id,
    rel.data_relato,
    rel.st[1] AS status_anterior,
    rel.st[2] AS status_novo,
    autor.name AS autor_relato,
    TRIM(regexp_replace(
        regexp_replace(
            regexp_replace(rel.description, 'Status alterado de <b>[^<]*</b> para <b>[^<]*</b>', ''),
            '<[^>]+>', ' ', 'g'),
        '\s+', ' ', 'g')) AS descricao_relato
FROM relatos AS rel
JOIN assignments AS a ON a.id = rel.assignment_id
JOIN assignment_incidents AS ai ON ai.assignment_id = a.id
JOIN people AS p ON p.id = a.requestor_id
JOIN incident_status AS ins ON ins.id = ai.incident_status_id
JOIN incident_types AS itt ON itt.id = ai.incident_type_id
JOIN teams AS t ON t.id = ai.team_id
LEFT JOIN people AS pp2 ON pp2.id = a.responsible_id
LEFT JOIN people AS autor ON autor.id = rel.autor_relato_id
LEFT JOIN contract_service_tags AS ctag ON ctag.id = ai.contract_service_tag_id
LEFT JOIN contracts AS cc ON cc.id = ctag.contract_id
LEFT JOIN people_addresses AS pa ON pa.id = cc.people_address_id
LEFT JOIN solicitation_category_matrices AS ssc ON ssc.id = ai.solicitation_category_matrix_id
LEFT JOIN solicitation_service_categories AS cat ON cat.id = ssc.service_category_id_1
WHERE ai.team_id IN (1003, 1098, 1091, 1145, 1149)
  AND rel.st IS NOT NULL
  AND rel.st[2] NOT IN ('Encerramento', 'Fechamento', 'Cancelado', 'Pedido Cancelado Via GeoBox')
ORDER BY rel.data_relato, ai.protocol;