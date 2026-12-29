-- Casa em Ordem — configuração do banco (Supabase)
-- Execute este arquivo inteiro no SQL Editor do Supabase.
-- Não apaga registros existentes nem os registros de teste.

alter table public.tasks add column if not exists schedule_type text not null default 'daily';
alter table public.tasks add column if not exists category text;

-- Categoriza tarefas já cadastradas sem alterar seus nomes.
update public.tasks set category = case
 when lower(title) like '%louça%' or lower(title) like '%pia%' or lower(title) like '%bancada%' or lower(title) like '%geladeira%' or lower(title) like '%almoço%' or lower(title) like '%janta%' or lower(title) like '%lanche%' then 'Cozinha'
 when lower(title) like '%roupa%' or lower(title) like '%lavar%' then 'Lavanderia'
 when lower(title) like '%banheiro%' then 'Banheiro'
 when lower(title) like '%cama%' or lower(title) like '%quarto%' then 'Quartos'
 when lower(title) like '%cão%' or lower(title) like '%cachorro%' or lower(title) like '%necessidade dos cães%' then 'Cães'
 when lower(title) like '%garagem%' or lower(title) like '%quintal%' or lower(title) like '%frente%' or lower(title) like '%varrer%' then 'Área externa'
 else coalesce(category,'Organização') end
where household_id='af9b227e-f370-4f0a-ae7e-07141e708427'::uuid;

-- Tarefas domésticas adicionais solicitadas; evita duplicar por nome.
insert into public.tasks (household_id,title,category,schedule_type)
select 'af9b227e-f370-4f0a-ae7e-07141e708427'::uuid,v.title,v.category,v.schedule_type
from (values
 ('Organizar dentro de casa','Organização','daily'),
 ('Limpar geladeira','Cozinha','occasional'),
 ('Colocar lixo para fora','Área externa','daily'),
 ('Limpar dentro dos armários','Organização','occasional')
) as v(title,category,schedule_type)
where not exists(select 1 from public.tasks t where t.household_id='af9b227e-f370-4f0a-ae7e-07141e708427'::uuid and lower(t.title)=lower(v.title));

-- Registro diário individual de cada tarefa. Preserva task_logs antigos.
create table if not exists public.daily_task_instances(
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households(id) on delete cascade,
 task_id uuid not null references public.tasks(id) on delete cascade,
 scheduled_date date not null,
 status text not null default 'pending' check(status in ('pending','completed')),
 completed_by_member_id uuid references public.household_members(id) on delete set null,
 completed_by_user_id uuid,
 completed_at timestamptz,
 created_at timestamptz not null default now(),
 unique(household_id,task_id,scheduled_date)
);
create index if not exists daily_task_instances_household_date_idx
 on public.daily_task_instances(household_id,scheduled_date desc);
alter table public.daily_task_instances enable row level security;
grant select,insert,update on public.daily_task_instances to authenticated;

drop policy if exists "Membros consultam tarefas diárias" on public.daily_task_instances;
create policy "Membros consultam tarefas diárias"
 on public.daily_task_instances for select to authenticated
 using(public.is_household_member(household_id));

drop policy if exists "Membros criam tarefas diárias" on public.daily_task_instances;
create policy "Membros criam tarefas diárias"
 on public.daily_task_instances for insert to authenticated
 with check(public.is_household_member(household_id));

drop policy if exists "Membros atualizam tarefas diárias" on public.daily_task_instances;
create policy "Membros atualizam tarefas diárias"
 on public.daily_task_instances for update to authenticated
 using(public.is_household_member(household_id))
 with check(public.is_household_member(household_id));

-- Registro das refeições por pessoa e data.
create table if not exists public.daily_meal_logs(
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households(id) on delete cascade,
 member_id uuid not null references public.household_members(id) on delete cascade,
 meal_type text not null check(meal_type in ('Almoço','Janta','Lanche')),
 meal_date date not null,
 created_by_user_id uuid,
 created_at timestamptz not null default now()
);
create index if not exists daily_meal_logs_household_date_idx
 on public.daily_meal_logs(household_id,meal_date desc);
alter table public.daily_meal_logs enable row level security;
grant select,insert on public.daily_meal_logs to authenticated;

drop policy if exists "Membros consultam refeições" on public.daily_meal_logs;
create policy "Membros consultam refeições"
 on public.daily_meal_logs for select to authenticated
 using(public.is_household_member(household_id));

drop policy if exists "Membros registram refeições" on public.daily_meal_logs;
create policy "Membros registram refeições"
 on public.daily_meal_logs for insert to authenticated
 with check(public.is_household_member(household_id));


-- Permissões para o resumo familiar que consulta laundry_stage_logs.
-- Mantém o acesso restrito aos membros da própria casa.
grant select on public.laundry_stage_logs to authenticated;
alter table public.laundry_stage_logs enable row level security;
drop policy if exists "Membros consultam etapas de lavanderia" on public.laundry_stage_logs;
create policy "Membros consultam etapas de lavanderia"
 on public.laundry_stage_logs for select to authenticated
 using (public.is_household_member(household_id));
