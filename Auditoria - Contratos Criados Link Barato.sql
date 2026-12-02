SELECT 
ct.contract_number AS numero_contrato,
p.id AS id_cliente,
tt.name AS tipo_cliente,
p.name nome_razao_social,
p.tx_id AS cnpj_cpf,
pa.city AS cidade_contrato,
pa.neighborhood AS bairro_contrato,
cp.description AS empresa_contrato,
cy.title AS tipo_contrato,

prot.protocolo_abertura,
prot.tipo_protocolo,
prot.data_abertura_protocolo,
prot.data_encerramento_protocolo,
prot.encerrado_por,

ct.parent_id AS contrato_agrupador,
COALESCE(sp.title, (
    SELECT string_agg(sp2.title, ' + ' ORDER BY f.id)
    FROM contracts f
    JOIN contract_items ci2 ON ci2.contract_id = f.id AND ci2.deleted = false
    JOIN service_products sp2 ON sp2.id = ci2.service_product_id
    WHERE f.parent_id = ct.id
)) AS servico_contrato,
COALESCE(caa.activation_date, (
    SELECT min(caa2.activation_date)
    FROM contracts f
    JOIN contract_assignment_activations caa2 ON caa2.contract_id = f.id
    WHERE f.parent_id = ct.id
)) AS data_ativacao_contrato,
ct.created AS data_criacao_contrato,

ct.v_status AS status_contrato,
ct.v_stage AS estagio_contrato,
v.name AS contrato_criado_por,
CASE 
	WHEN pvend.name IS NULL THEN 'sem_vendedor_vinculado'
	ELSE pvend.name 
END AS vendedor_1_contrato,
ct.amount AS valor_contrato,
frt.title AS fatura_criada,
fn.title AS fatura_natureza_financeira,
fo.title AS fatura_operacao_financeira,
CASE WHEN frt.id IS NULL AND ct.parent_id IS NOT NULL THEN 'faturado no agrupador ' || ct.parent_id::text
     WHEN frt.id IS NULL THEN 'sem fatura'
     WHEN frt.deleted THEN 'sim' ELSE 'não' END AS fatura_excluida,
CASE WHEN frt.id IS NULL AND ct.parent_id IS NOT NULL THEN 'faturado no agrupador ' || ct.parent_id::text
     WHEN frr.id IS NULL THEN 'sem recebimento'
     WHEN frr.deleted THEN 'sim' ELSE 'não' END AS recebimento_excluido,
frt.expiration_date AS vencimento_fatura,
frt.balance AS saldo_em_aberto,
CASE
    WHEN frt.id IS NULL AND ct.parent_id IS NOT NULL THEN 'faturado no agrupador ' || ct.parent_id::text
    WHEN frt.id IS NULL THEN 'sem fatura'
    WHEN frt.deleted THEN 'excluída'
    WHEN frt.balance = 0 THEN 'paga'
    WHEN frt.expiration_date < CURRENT_DATE THEN 'vencida'
    ELSE 'a vencer'
END AS situacao_fatura,
frt.title_amount AS valor_fatura,
frr.receipt_date AS data_recebimento,
frr.amount AS valor_recebimento

FROM contracts AS ct
JOIN people AS p ON p.id = ct.client_id
JOIN people_addresses AS pa ON pa.id = ct.people_address_id
JOIN tx_types AS tt ON tt.id = p.type_tx_id
JOIN companies_places AS cp ON cp.id = ct.company_place_id
JOIN contract_types AS cy ON cy.id = ct.contract_type_id
JOIN v_users AS v ON v.id = ct.created_by
LEFT JOIN people AS pvend ON pvend.id = ct.seller_1_id
LEFT JOIN contract_assignment_activations AS caa ON caa.contract_id = ct.id
LEFT JOIN financial_receivable_titles AS frt ON frt.contract_id = ct.id AND frt.title LIKE '%FAT%'
LEFT JOIN financial_receipt_titles AS frr ON frr.financial_receivable_title_id = frt.id
LEFT JOIN financers_natures AS fn ON fn.id = frt.financer_nature_id
LEFT JOIN financial_operations AS fo ON fo.id = frt.financial_operation_id
LEFT JOIN contract_items AS ci ON ci.contract_id = ct.id AND ci.deleted = false
LEFT JOIN service_products AS sp ON sp.id = ci.service_product_id
LEFT JOIN LATERAL (
    SELECT ai.protocol          AS protocolo_abertura,
           it.title             AS tipo_protocolo,
           a.created            AS data_abertura_protocolo,
           a.conclusion_date    AS data_encerramento_protocolo,
           enc.encerrado_por
    FROM assignment_incidents ai
    JOIN assignments a ON a.id = ai.assignment_id
    JOIN incident_types it ON it.id = ai.incident_type_id
    LEFT JOIN contract_service_tags cst ON cst.id = ai.contract_service_tag_id
    LEFT JOIN LATERAL (                              -- relato de encerramento (progresso 100%)
        SELECT vu.name AS encerrado_por
        FROM reports r
        JOIN v_users vu ON vu.id = r.created_by
        WHERE r.assignment_id = a.id
          AND r.progress = 100
        ORDER BY r.created DESC
        LIMIT 1
    ) enc ON true
    WHERE ai.client_id = ct.client_id
      AND ai.incident_type_id IN (2615, 1203, 1676)  -- ADESÃO / ATIVAÇÃO / ALTERAÇÃO CLIENTE LB
      AND ai.incident_status_id = 4                  -- Encerramento
      AND (cst.contract_id IS NULL OR cst.contract_id = ct.id)
      AND a.created BETWEEN ct.created - interval '30 days' AND ct.created + interval '30 days'
      AND (ct.id <> 177814 OR ai.protocol = 20263978943)  -- exceção: 1º encerrado do 177814 foi OS cancelada
    ORDER BY (ai.incident_type_id = 1676), a.created   -- adesão/ativação antes de alteração
    LIMIT 1
) prot ON true

WHERE ct.created >= '2026-01-01'
  AND ct.created <  '2027-01-01'
  AND ct.contract_type_id IN (8, 9)
  AND ct.id NOT IN (175533)

ORDER BY ct.id, frt.expiration_date, frr.receipt_date