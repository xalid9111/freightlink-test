-- 0160: bad words are masked, nothing is refused, clean words stay. Rolled back.
\set a '''a0000000-0000-4000-8000-000000000021'''
begin;
reset role;
select tests.check(public._mask_words('Siktir get') = '*** get' and public._mask_words('SİKTİR') = '***', 'W1 az, big letters too');
select tests.check(public._mask_words('иди нахуй, блять!') = 'иди ***, ***!', 'W2 ru');
select tests.check(public._mask_words('what the FUCKING shit') = 'what the *** ***', 'W3 en');
select tests.check(public._mask_words('你他妈的好') = '你***好', 'W4 zh, no spaces');
select tests.check(bool_and(public._mask_words(t) = t), 'W5 ordinary words untouched') from unnest(array[
  'Yükü götürürəm, götür gəl', 'Amina, sık sık yaz', 'sıkıştı trafik', 'piçilti', 'Gömrük peşəkar', 'Bakı → İstanbul 22 T',
  'страховка, хутор, командир, не психуй', 'Scunthorpe shitake assistant', 'Mercedes Actros 1845', '+994 50 123 45 67',
  'Loqistika şirkəti, içki yoxdur', 'требуется водитель кат. СЕ', 'ტვირთი თბილისიდან', '货物从巴库到第比利斯', 'https://maps.google.com/?q=40.4,49.8']) t;
select tests.check(public._mask_words(null) is null and public._mask_words('') = '', 'W6 empty stays empty');
insert into public.cargo (id, owner_id, pickup_country, pickup_city, destination_country, destination_city, weight_kg, offered_price, pickup_date, description)
values ('c0000000-0000-4000-8000-0000000019a2', :a, 'Azerbaijan', 'Baku', 'Georgia', 'Batumi', 1000, 100, current_date, 'tez lazımdır, siktir');
select tests.check((select description = 'tez lazımdır, ***' and pickup_city = 'Baku' and weight_kg = 1000 from public.cargo where id = 'c0000000-0000-4000-8000-0000000019a2'),
  'T1 a new load: only the word masked');
update public.cargo set description = 'сука' where id = 'c0000000-0000-4000-8000-0000000019a2';
select tests.check((select description = '***' from public.cargo where id = 'c0000000-0000-4000-8000-0000000019a2'), 'T2 an edit too');
select tests.check((select count(*) = 17 from pg_trigger where tgname = 'ab_mask_words'), 'T3 all 17 tables');
set role authenticated;
select tests.login(:a);
select tests.check(tests.err($$ select * from public.blocked_words $$) is not null
               and tests.err($$ select public._mask_words('x') $$) is not null, 'S1 the list is server only');
reset role;
select tests.summary('SÖZ SÜZGƏCİ (0160)');
rollback;
