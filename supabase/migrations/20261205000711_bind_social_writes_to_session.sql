-- La app incluye el actor capturado al iniciar la operación. Las políticas RLS
-- y el trigger lo comparan con auth.uid(); no se concede autorización al cliente.
-- Si cambia el token mientras una petición espera, la nueva cuenta no puede
-- guardar un favorito, abrir un chat o enviar texto en nombre del actor previo.
grant insert (user_id) on public.favorites to authenticated;
grant insert (buyer_id) on public.conversations to authenticated;
grant insert (sender_id) on public.messages to authenticated;
