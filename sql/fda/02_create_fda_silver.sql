create schema if not exists silver;


create table if not exists silver.fda_drug_enforcement (
	recall_number text primary key,
	event_id text not null,
	status text not null,
	classification text not null,
	product_type text,
	product_description text,
	code_info text,
	product_quantity text,
	reason_for_recall text,
	recalling_firm text,
	address_1 text,
	address_2 text,
	city text,
	state text,
	postal_code text,
	country text,
	voluntary_mandated text,
	distribution_pattern text,
	recall_initiation_date date,
	center_classification_date date,
	report_date date,
	termination_date date
);


create table if not exists silver.fda_drug_enforcement_rejected(
	stg_row_id bigint primary key,
	recall_number text,
	raw_data jsonb not null,
	loaded_at timestamptz not null,
	rejected_at timestamptz not null default current_timestamp,
	reason text not null,
	resolved_at timestamptz
);


create or replace view silver.fda_drug_enforcement_candidates as
	with latest as (
	select fda.*, row_number() over (partition by fda.recall_number order by fda.loaded_at desc, fda.stg_row_id desc) as rnk
		from raw.fda_drug_enforcement fda),
	checked as (
	select t.*,
	nullif(concat_Ws(', ',
			case when t.event_id is null then 'event_id is null' end,
			case when t.status is null then 'status is null' end, 
			case when t.classification is null then 'classification is null' end,
			case when t.report_date is null then 'report_date is null' end,
			case when t.recall_number is null then 'recall_number is null' end
		),'') as reason
	from (
	select 
	    nullif(latest.recall_number,'') as recall_number,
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
		to_date(nullif(raw_data ->> 'termination_date',''),'YYYYMMDD') as termination_date,
		stg_row_id,
		raw_data,
		loaded_at
		 from latest where rnk = 1) as t)
	select c.*
	from checked c;


alter table silver.fda_drug_enforcement_rejected add if not exists last_arrived_at timestamptz;


