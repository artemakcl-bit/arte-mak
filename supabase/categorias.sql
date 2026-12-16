-- Categorías de Arte Mak, en orden alfabético. Pegar en Supabase > SQL Editor > Run.
insert into public.categorias (id, data, actualizado) values
  ('accesorios', jsonb_build_object('id','accesorios','nombre','Accesorios','orden',0,'actualizado',1797420905799), now()),
  ('arte-digital', jsonb_build_object('id','arte-digital','nombre','Arte digital','orden',1,'actualizado',1797420905799), now()),
  ('canvas', jsonb_build_object('id','canvas','nombre','Canvas','orden',2,'actualizado',1797420905799), now()),
  ('carteras', jsonb_build_object('id','carteras','nombre','Carteras','orden',3,'actualizado',1797420905799), now()),
  ('chaquetas', jsonb_build_object('id','chaquetas','nombre','Chaquetas','orden',4,'actualizado',1797420905799), now()),
  ('fundas-de-cojines', jsonb_build_object('id','fundas-de-cojines','nombre','Fundas de cojines','orden',5,'actualizado',1797420905799), now()),
  ('hogar-y-escritorio', jsonb_build_object('id','hogar-y-escritorio','nombre','Hogar y escritorio','orden',6,'actualizado',1797420905799), now()),
  ('loza', jsonb_build_object('id','loza','nombre','Loza','orden',7,'actualizado',1797420905799), now()),
  ('obras-enmarcadas', jsonb_build_object('id','obras-enmarcadas','nombre','Obras enmarcadas','orden',8,'actualizado',1797420905799), now()),
  ('obras-para-enmarcar', jsonb_build_object('id','obras-para-enmarcar','nombre','Obras para enmarcar','orden',9,'actualizado',1797420905799), now()),
  ('plantas', jsonb_build_object('id','plantas','nombre','Plantas','orden',10,'actualizado',1797420905799), now()),
  ('poleras', jsonb_build_object('id','poleras','nombre','Poleras','orden',11,'actualizado',1797420905799), now()),
  ('scrapbooking', jsonb_build_object('id','scrapbooking','nombre','Scrapbooking','orden',12,'actualizado',1797420905799), now()),
  ('terrarios', jsonb_build_object('id','terrarios','nombre','Terrarios','orden',13,'actualizado',1797420905799), now()),
  ('totebag', jsonb_build_object('id','totebag','nombre','Totebag','orden',14,'actualizado',1797420905799), now())
on conflict (id) do nothing;
