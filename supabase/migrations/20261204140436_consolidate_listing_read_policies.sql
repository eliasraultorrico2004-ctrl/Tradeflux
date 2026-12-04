-- Una política por rol evita evaluar dos políticas permisivas en cada lectura.
-- El visitante solo ve activos; el titular conserva sus anuncios privados.
drop policy listings_read_active on public.listings;
drop policy listings_read_own on public.listings;
create policy listings_read_active on public.listings for select to anon
  using (status = 'active');
create policy listings_read_authenticated on public.listings for select to authenticated
  using (status = 'active' or owner_id = (select auth.uid()));
