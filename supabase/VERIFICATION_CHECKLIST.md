# RLS Verification Checklist

Run these after applying the migration in the Supabase SQL Editor.

## 1. Confirm RLS is enabled on every table

```sql
select tablename, rowsecurity
from pg_tables
where schemaname = 'public'
order by tablename;
```

Every row must show `rowsecurity = true`.

## 2. Confirm policies exist for every table

```sql
select tablename, policyname, cmd
from pg_policies
where schemaname = 'public'
order by tablename, cmd;
```

You should see 4 policies (SELECT, INSERT, UPDATE, DELETE) per table (8 tables = 32 policies).

## 3. Test cross-user isolation (SQL Editor as service_role, then switch)

### a. Create two test users via Supabase Auth (Dashboard > Authentication > Add user) or:
```sql
-- Run as service_role (bypasses RLS)
insert into auth.users (id, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'alice@test.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'bob@test.com',   crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now());
```

### b. Insert test data as service_role (bypasses RLS):
```sql
insert into public.profiles (id, name) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Alice'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Bob');

insert into public.workouts (user_id, source, sport, start_time) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'manual', 'running', now()),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'manual', 'cycling', now());
```

### c. Simulate Alice's session and verify she only sees her own rows:
```sql
-- Impersonate Alice
set local role authenticated;
set local request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"}';

select * from public.profiles;   -- should return only Alice
select * from public.workouts;   -- should return only Alice's running workout
```

### d. Confirm Alice cannot update/delete Bob's data:
```sql
-- Still as Alice
delete from public.workouts
where user_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
-- Should delete 0 rows

update public.profiles
set name = 'Hacked'
where id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
-- Should update 0 rows
```

### e. Reset role:
```sql
reset role;
reset request.jwt.claims;
```

## 4. Quick sanity: insert with wrong user_id is blocked

```sql
set local role authenticated;
set local request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"}';

-- This should fail (policy violation)
insert into public.workouts (user_id, source, sport, start_time)
values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'manual', 'running', now());
```

## 5. Clean up test data

```sql
reset role;
reset request.jwt.claims;
delete from public.profiles where id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
delete from auth.users where id in ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
```
