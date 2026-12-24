# Referencia Técnica: Migraciones Zero-Downtime (Neon/PostgreSQL) y MongoDB

## 1. Patrones Zero-Downtime en PostgreSQL (Neon)

### A. Protección de locks obligatoria
En toda migración DDL sobre tablas en producción:
```sql
SET LOCAL lock_timeout = '2s';
SET LOCAL statement_timeout = '30s';
```
Si el lock no se adquiere en 2 segundos, la migración aborta limpiamente en lugar de encolar todo el tráfico entrante detrás de un `ACCESS EXCLUSIVE LOCK`.

### B. Añadir `NOT NULL` en tabla poblada sin bloquear tráfico
```sql
-- Paso 1: Agregar constraint sin escanear filas existentes (lock mínimo)
ALTER TABLE orders ADD CONSTRAINT orders_customer_id_not_null
  CHECK (customer_id IS NOT NULL) NOT VALID;

-- Paso 2: Validar filas existentes permitiendo lecturas/escrituras (SHARE UPDATE EXCLUSIVE)
ALTER TABLE orders VALIDATE CONSTRAINT orders_customer_id_not_null;

-- Paso 3: Promover a NOT NULL (instantáneo en Postgres 12+ usando el constraint validado)
ALTER TABLE orders ALTER COLUMN customer_id SET NOT NULL;

-- Paso 4: Limpiar constraint redundante
ALTER TABLE orders DROP CONSTRAINT orders_customer_id_not_null;
```

### C. Renombrar columna o cambiar tipo (Expand → Migrate → Contract)
1. **Expand (Release 1):** Agregar nueva columna nullable; la app escribe en ambas columnas (*dual-write*) y lee con fallback `COALESCE(new_col, old_col)`.
2. **Backfill (Script en lotes):** Rellenar filas históricas en lotes de 1,000–5,000 filas con pausas cortas para evitar bloat y picos de I/O.
3. **Switch (Release 2):** La app lee y escribe exclusivamente `new_col` (y se valida `NOT NULL` si aplica).
4. **Contract (Release 3):** Eliminar `old_col` cuando ninguna instancia en ejecución la referencie.

### D. Índices sin bloqueo
- Ejecutar **siempre** vía `DIRECT_URL` (nunca `-pooler`) y **fuera de un bloque `BEGIN/COMMIT`**:
```sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_orders_user_created
  ON orders (user_id, created_at DESC);
```
- Si falla a mitad, deja un índice `INVALID` que debe eliminarse con `DROP INDEX CONCURRENTLY`.

### E. Compatibilidad con la versión desplegada
Durante un despliegue, y después de un rollback, el **código anterior** trabaja con el **esquema nuevo**. Clasifica cada sentencia:

| Cambio | ¿Funciona el código anterior? | Qué hacer |
| :--- | :--- | :--- |
| Tabla nueva, columna nullable o con `DEFAULT`, índice no único | Sí | Un release |
| Columna obligatoria sin `DEFAULT` | No: sus `INSERT` fallan | `DEFAULT` o nullable primero, obligatoria en otro release |
| `CHECK`, `UNIQUE`, FK o longitud más estrictos | Solo si ya cumplía la regla | Desplegar antes el código que la cumple y limpiar los datos |
| Valor nuevo en un estado o enum | Solo si tolera valores desconocidos | Desplegar antes el código que lo sabe leer; escribirlo después |
| Renombrar, borrar o cambiar de tipo | No | Expand → Migrate → Contract (sección C) |
| Reescribir datos con otro significado | No, aunque no dé error | Columna nueva; nunca reutilizar la antigua |

**Comprobación real:** aplica la migración en el Postgres local y ejecuta contra ese esquema los tests de integración del commit desplegado, en una copia aparte:
```powershell
git worktree add ../compat-check <sha-desplegado>
# en ../compat-check: instalar dependencias y correr los tests con DATABASE_URL apuntando a la base ya migrada, sin volver a migrar
git worktree remove ../compat-check
```
Si los tests recrean o migran la base por su cuenta, esta prueba no vale: usa las consultas principales del código anterior.

### F. Seguridad de conexión en Neon
- Producción: `postgresql://user:pass@ep-xxx-pooler.region.aws.neon.tech/neondb?sslmode=require&channel_binding=require`
- Migraciones (`DIRECT_URL`): `postgresql://user:pass@ep-xxx.region.aws.neon.tech/neondb?sslmode=require&channel_binding=require`
- Antes de migrar producción con cambios no triviales, probar en una rama temporal de Neon (*Neon Branching*).

---

## 2. Checklist de Producción para MongoDB (Uso Condicional por ADR)

1. **Regla ESR en índices compuestos:**
   - **E (Equality):** Campos filtrados con `=` primero.
   - **S (Sort):** Campos usados en `.sort(...)` segundo (evita ordenamiento en memoria de 32 MB).
   - **R (Range):** Campos con `$gt`, `$gte`, `$lt`, `$lte`, `$in` al final.
2. **Verificación obligatoria en desarrollo:**
   - Correr `explain("executionStats")` en cada consulta crítica.
   - Rechazar cualquier ruta caliente con `stage: "COLLSCAN"` o ratio `totalDocsExamined / nReturned` desproporcionado.
3. **Límites seguros:**
   - Ningún array indexado puede crecer sin cota (máximo práctico ~500–1,000 elementos).
   - Usar `projection` para retornar solo los campos necesarios.
   - Aplicar `.maxTimeMS(5000)` en consultas complejas y `writeConcern: { w: "majority" }` en producción.
