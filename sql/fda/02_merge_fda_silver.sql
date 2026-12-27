--- Update the rejected row with the new identical arrival
update silver.fda_drug_enforcement_rejected fder set last_arrived_at = fc.loaded_at from  silver.fda_drug_enforcement_candidates fc where fc.raw_data = fder.raw_data and fder.last_arrived_at is distinct from  fc.loaded_at;

--- Insert the rejected candidates
insert into silver.fda_drug_enforcement_rejected (
	stg_row_id,
	recall_number,
	raw_data,
	loaded_at, 
	reason,
	last_arrived_at
)
select stg_row_id, recall_number, raw_data, loaded_at, reason, loaded_at from silver.fda_drug_enforcement_candidates fdec
where reason is not null and not exists (select 1 from silver.fda_drug_enforcement_rejected fd where fdec.raw_data = fd.raw_data);

-- merge candidates into silver
merge into silver.fda_drug_enforcement t using (
	select  *
from silver.fda_drug_enforcement_candidates
where reason is null
) s
on s.recall_number = t.recall_number
when matched and (t.event_id, t.status, t.classification, t.product_type, t.product_description, t.code_info, t.product_quantity, t.reason_for_recall, t.recalling_firm, t.address_1, t.address_2, t.city,
t.state, t.postal_code, t.country, t.voluntary_mandated, t.distribution_pattern, t.recall_initiation_date, t.center_classification_date, t.report_date, t.termination_date) is distinct from (s.event_id, s.status, s.classification, s.product_type, s.product_description, s.code_info, s.product_quantity, s.reason_for_recall, s.recalling_firm, s.address_1, s.address_2, s.city,
s.state, s.postal_code, s.country, s.voluntary_mandated, s.distribution_pattern, s.recall_initiation_date,s.center_classification_date, s.report_date, s.termination_date)
then update set (event_id, status, classification,product_type, product_description, code_info, product_quantity, reason_for_recall, recalling_firm, address_1, address_2, city,
state, postal_code, country, voluntary_mandated, distribution_pattern, recall_initiation_date, center_classification_date, report_date, termination_date) =
(s.event_id, s.status, s.classification, s.product_type, s.product_description, s.code_info, s.product_quantity, s.reason_for_recall, s.recalling_firm, s.address_1, s.address_2, s.city,
s.state, s.postal_code, s.country, s.voluntary_mandated, s.distribution_pattern, s.recall_initiation_date,s.center_classification_date, s.report_date, s.termination_date)
when not matched then
insert (recall_number, event_id, status, classification, product_type, product_description, code_info, product_quantity, reason_for_recall, recalling_firm, address_1, address_2, city,
state, postal_code, country, voluntary_mandated, distribution_pattern, recall_initiation_date, center_classification_date, report_date, termination_date)
values (s.recall_number, s.event_id, s.status, s.classification, s.product_type, s.product_description, s.code_info, s.product_quantity, s.reason_for_recall, s.recalling_firm, s.address_1, s.address_2, s.city,
s.state, s.postal_code, s.country, s.voluntary_mandated, s.distribution_pattern, s.recall_initiation_date,s.center_classification_date, s.report_date, s.termination_date);


-- mark the rejected as resolved
	
update silver.fda_drug_enforcement_rejected fder
set resolved_at = now()
where exists (select 1 from silver.fda_drug_enforcement_candidates fe where fe.stg_row_id > fder.stg_row_id and fder.recall_number = fe.recall_number
and fe.reason is null
) and fder.resolved_at is null;


