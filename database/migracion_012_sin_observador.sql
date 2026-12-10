-- Migración 012: ya no existe el papel de observador. Todos los miembros de un equipo son colaboradores.
-- Postgres no permite borrar un valor de un enum sin rehacer el tipo y las funciones que lo usan, así que
-- 'observador' se renombra a 'lider': solo lo devuelve rol_en_repo para quien creó el equipo (lee las
-- incidencias pero no las toma) y nunca se guarda en una fila. Se puede ejecutar más de una vez.

begin;

do $$ begin
  if exists (select 1 from pg_enum e join pg_type t on t.oid = e.enumtypid
             where t.typname = 'rol_equipo' and e.enumlabel = 'observador') then
    update miembros_equipo set rol = 'colaborador' where rol::text = 'observador';
    update invitaciones set rol = 'colaborador' where rol::text = 'observador';
    alter type rol_equipo rename value 'observador' to 'lider';
  end if;
end $$;

-- Ningún miembro ni invitación puede tener otro papel que colaborador.
alter table miembros_equipo drop constraint if exists miembros_solo_colaborador;
alter table miembros_equipo add constraint miembros_solo_colaborador check (rol = 'colaborador');
alter table invitaciones drop constraint if exists invitaciones_solo_colaborador;
alter table invitaciones add constraint invitaciones_solo_colaborador check (rol = 'colaborador');

-- El líder lee las incidencias de sus repositorios como 'lider': cambiar_estado exige 'colaborador',
-- así que no puede tomar ni corregir; gestiona con asignar_incidencia y resolver_descarte.
create or replace function rol_en_repo(p_repo uuid)
returns rol_equipo language sql stable security definer set search_path = public as $$
  select coalesce(
    (select m.rol from repositorios r join miembros_equipo m on m.equipo_id = r.equipo_id
     where r.id = p_repo and m.usuario_id = auth.uid()),
    (select 'lider'::rol_equipo from repositorios r join equipos e on e.id = r.equipo_id
     where r.id = p_repo and e.creado_por = auth.uid())
  );
$$;

commit;
