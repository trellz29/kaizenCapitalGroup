-- Kaizen back office — seed content (safe to re-run)
-- NOTE: tier prices are PLACEHOLDERS pending Trellz's decision. Change with a
-- simple UPDATE, e.g.  update membership_tiers set price_monthly = 199 where id='apprentice';

insert into public.membership_tiers (id, name, price_monthly, rank, sort, features) values
  ('apprentice',   'Apprentice',     149,  1, 1, '["Full course library","Daily signals to Telegram","Weekly group Q&A replay","Community channel"]'),
  ('cohort',       'Academy Cohort', 499,  2, 2, '["Everything in Apprentice","Live weekly cohort sessions","12-week roadmap","Trade reviews on your charts","Priority signal breakdowns"]'),
  ('inner_circle', 'Inner Circle',  1500,  3, 3, '["1-on-1 mentor pairing","Private monthly strategy call","Capital allocation review","Prop-firm funding support","Direct desk access"]')
on conflict (id) do nothing;

insert into public.mentors (name, role, tags, initial, sort) values
  ('Trellz P.',       'Founder · Gold & FX',       '{XAU,Macro}',        'T', 1),
  ('The Alpha Desk',  'Manual gold specialists',   '{Scalping,TMGM}',    'A', 2),
  ('Kay',             'COO · Member success',      '{Onboarding}',       'K', 3)
on conflict do nothing;

-- Courses (min_rank 0 = visible to all members; raise to gate by tier).
-- 'Prop Firm Mastery' gated to Inner Circle (rank 3) as an example.
insert into public.courses (slug, title, description, level, instructor, lesson_count, min_rank, sort) values
  ('foundations',      'Foundations of Capital Markets', 'How FX, gold and indices move, order types, sessions and the language of the desk.', 'beginner',  'KCG Desk', 12, 0, 1),
  ('risk-sizing',      'Risk & Position Sizing',         'Risk per trade, R multiples and drawdown control — the math that keeps you in the game.', 'core',      'KCG Desk',  9, 0, 2),
  ('xau-scalping',     'Gold (XAU) Scalping System',     'The intraday gold model behind the flagship fund — setups, triggers and session timing.', 'signature', 'The Alpha Desk', 14, 0, 3),
  ('market-structure', 'Reading Market Structure',       'Break of structure, liquidity, supply & demand — reading a chart like the desk does.', 'core',      'KCG Desk', 11, 0, 4),
  ('kcg-playbook',     'The KCG Playbook',               'Every A+ setup the firm trades, with entry checklists and real examples.', 'signature', 'Trellz P.', 18, 0, 5),
  ('prop-firm',        'Prop Firm Mastery',              'Pass funded challenges and scale — rules, psychology and the KCG challenge routine.', 'advanced',  'KCG Desk', 10, 3, 6),
  ('professors-course','The Professor''s Course',        'Guest masterclass series. [TODO: instructor, focus, lesson count].', 'guest',   'TBC', 0, 0, 7),
  ('decus-course',     'The Decus Course',               'Partner masterclass with Decus Capital. [TODO: focus, level, lesson count].', 'partner', 'Decus Capital', 0, 0, 8)
on conflict (slug) do nothing;
