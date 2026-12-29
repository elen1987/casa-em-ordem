-- Correção da tabela de refeições do Casa em Ordem
-- Execute este script no Supabase > SQL Editor > New query.
-- É idempotente: não apaga nem altera registros existentes.

create table if not exists public.daily_meal_logs (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  member_id uuid not null references public.household_members(id) on delete cascade,
  meal_type text not null check (meal_type in ('Almoço','Janta','Lanche')),
  meal_date date not null,
  created_by_user_id uuid,
  created_at timestamptz not null default now()
);

create index if not exists daily_meal_logs_household_date_idx
  on public.daily_meal_logs (household_id, meal_date desc);

alter table public.daily_meal_logs enable row level security;

grant select, insert on public.daily_meal_logs to authenticated;

drop policy if exists "Membros consultam refeições" on public.daily_meal_logs;
create policy "Membros consultam refeições"
  on public.daily_meal_logs for select to authenticated
  using (public.is_household_member(household_id));

drop policy if exists "Membros registram refeições" on public.daily_meal_logs;
create policy "Membros registram refeições"
  on public.daily_meal_logs for insert to authenticated
  with check (public.is_household_member(household_id));

notify pgrst, 'reload schema';
