with latest as (
select * from (
select fde.*, row_number() over (partition by fde.recall_number order by fde.loaded_at, fde.stg_row_id desc) as rnk
from raw.fda_drug_enforcement fde)
where rnk = 1)



merge into silver.fda_drug_enforcement t using (
	select  nullif(latest.recall_number,'') as recall_number,
	nullif(raw_data ->> 'event_id','') as event_id,
	nullif(raw_data ->> 'status','') as status,
	nullif(raw_data ->> 'classification','') as classification,
	nullif(raw_data ->> 'product_type','') as product_type,
	nullif(raw_data ->> 'product_description','') as product_description,
	nullif(raw_data ->> 'code_info','') as code_info,
	nullif(raw_data ->> 'product_quantity','') as product_quantity,
	nullif(raw_data ->> 'reason_for_recall','') as reason_for_recall,
	nullif(raw_data ->> 'recalling_firm','') as recalling_firm,
	nullif(raw_data ->> 'address_1','') as address_1,
	nullif(raw_data ->> 'address_2','') as address_2,
	nullif(raw_data ->> 'city','') as city,
	nullif(raw_data ->> 'state','') as state,
	nullif(raw_data ->> 'postal_code','') as postal_code,
	nullif(raw_data ->> 'country','') as country,
	nullif(raw_data ->> 'voluntary_mandated','') as voluntary_mandated,
	nullif(raw_data ->> 'distribution_pattern','') as distribution_pattern,
	to_date(nullif(raw_data ->> 'recall_initiation_date',''),'YYYYMMDD') as recall_initiation_date,
	to_date(nullif(raw_data ->> 'center_classification_date',''),'YYYYMMDD') as center_classification_date,
	to_date(nullif(raw_data ->> 'report_date',''),'YYYYMMDD') as report_date,
	to_date(nullif(raw_data ->> 'termination_date',''),'YYYYMMDD') as termination_date
from latest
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
s.state, s.postal_code, s.country, s.voluntary_mandated, s.distribution_pattern, s.recall_initiation_date,s.center_classification_date, s.report_date, s.termination_date)
