-- Casa em Ordem: executar uma vez no Supabase SQL Editor. Não apaga dados existentes.
alter table public.tasks add column if not exists schedule_type text not null default 'daily';
alter table public.tasks add column if not exists category text;

insert into public.tasks (household_id,title,category,schedule_type)
select 'af9b227e-f370-4f0a-ae7e-07141e708427'::uuid,v.title,v.category,v.schedule_type
from (values
 ('Organizar dentro de casa','Organização','daily'),
 ('Limpar geladeira','Organização','occasional'),
 ('Colocar lixo para fora','Organização','daily'),
 ('Limpar dentro dos armários','Organização','occasional')
) as v(title,category,schedule_type)
where not exists(select 1 from public.tasks t where t.household_id='af9b227e-f370-4f0a-ae7e-07141e708427'::uuid and lower(t.title)=lower(v.title));

create table if not exists public.daily_meal_logs(
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households(id) on delete cascade,
 member_id uuid not null references public.household_members(id) on delete cascade,
 meal_type text not null check(meal_type in ('Almoço','Janta','Lanche')),
 meal_date date not null,
 created_by_user_id uuid,
 created_at timestamptz not null default now()
);
create index if not exists daily_meal_logs_household_date_idx on public.daily_meal_logs(household_id,meal_date desc);
alter table public.daily_meal_logs enable row level security;
grant select,insert on public.daily_meal_logs to authenticated;
drop policy if exists "Membros consultam refeições" on public.daily_meal_logs;
create policy "Membros consultam refeições" on public.daily_meal_logs for select to authenticated using(public.is_household_member(household_id));
drop policy if exists "Membros registram refeições" on public.daily_meal_logs;
create policy "Membros registram refeições" on public.daily_meal_logs for insert to authenticated with check(public.is_household_member(household_id));
-- A tabela daily_task_instances e os registros de teste são preservados.
