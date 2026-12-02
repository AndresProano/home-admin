-- ============================================================
-- Arreglo: los pagos de tarjeta / transferencias no sumaban a la cuenta de destino.
-- migration-importar.sql redefinía aplicar_movimiento_a_saldo() con una versión
-- vieja sin transferencias. Esto restaura la versión completa. Idempotente.
-- ============================================================

-- Saldos: gasto resta, ingreso suma, transferencia resta del origen y suma al destino.
create or replace function aplicar_movimiento_a_saldo()
returns trigger as $$
begin
  if coalesce(current_setting('app.sin_saldo', true), '') = 'on' then
    return coalesce(new, old);
  end if;

  -- deshacer el efecto anterior
  if tg_op in ('UPDATE', 'DELETE') then
    if old.account_id is not null then
      update bank_accounts
      set balance = balance - (case when old.type = 'income' then old.amount else -old.amount end)
      where id = old.account_id and owner_id = old.owner_id;
    end if;
    if old.type = 'transfer' and old.to_account_id is not null then
      update bank_accounts set balance = balance - old.amount
      where id = old.to_account_id and owner_id = old.owner_id;
    end if;
  end if;

  -- aplicar el efecto nuevo
  if tg_op in ('INSERT', 'UPDATE') then
    if new.account_id is not null then
      update bank_accounts
      set balance = balance + (case when new.type = 'income' then new.amount else -new.amount end)
      where id = new.account_id and owner_id = new.owner_id;
    end if;
    if new.type = 'transfer' and new.to_account_id is not null then
      update bank_accounts set balance = balance + new.amount
      where id = new.to_account_id and owner_id = new.owner_id;
    end if;
  end if;

  return coalesce(new, old);
end;
$$ language plpgsql security definer set search_path = public;

drop trigger if exists trg_movimiento_saldo on expenses;
create trigger trg_movimiento_saldo
  after insert or delete or update of amount, type, account_id, to_account_id on expenses
  for each row execute function aplicar_movimiento_a_saldo();

-- ------------------------------------------------------------
-- Para revisar: transferencias registradas. Las que se hicieron mientras el
-- trigger estaba roto restaron del origen pero NO sumaron al destino.
-- Cuadra el saldo de la tarjeta desde la app (Cuentas → editar → "¿Cuánto debes hoy?").
-- ¡No borres esas transferencias para rehacerlas ANTES de cuadrar el saldo! Al borrarlas
-- se restaría del destino algo que nunca se sumó. Una vez cuadrado a mano, ya quedan
-- consistentes y se pueden editar o borrar normalmente.
-- ------------------------------------------------------------
-- select e.date, e.description, e.amount, b.name as destino, b.balance
-- from expenses e join bank_accounts b on b.id = e.to_account_id
-- where e.type = 'transfer'
-- order by e.date desc;
