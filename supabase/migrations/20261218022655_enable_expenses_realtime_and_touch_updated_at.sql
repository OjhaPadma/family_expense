alter publication supabase_realtime add table public.expenses;

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger expenses_touch
  before update on public.expenses
  for each row execute function public.touch_updated_at();
