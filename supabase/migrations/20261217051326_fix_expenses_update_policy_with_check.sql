drop policy expenses_update on public.expenses;

create policy expenses_update on public.expenses
  for update
  using (user_id = auth.uid())
  with check (user_id = auth.uid() and public.is_family_member(family_id));
