# QA: importación de la base latinoamericana histórica

Fecha de revisión: 2026-12-24. La revisión de archivos se hizo localmente, sin incluir las bases originales en GitHub ni importar registros en una cuenta de producción.

## Inventario y comparación

| Archivo | Registros de datos | Resultado |
| --- | ---: | --- |
| ingredients(1).csv | 4.700 | 4.700 IDs distintos; los 4.700 campos Alimento coinciden con ID. Nombre es la descripción. |
| Base Latinoamérica v1.xlsx | 4.698 | 4.698 IDs coinciden con el CSV; 4.263 filas tienen una o más celdas de fecha en columnas nutricionales (10.182 celdas); 3.773 filas tienen fechas en kcal, proteínas, hidratos o lípidos. |

El XLSX no es una copia numéricamente equivalente del CSV; tampoco debe reconstruirse convirtiendo fechas en números o sustituyendo por ceros. Se observan diferencias adicionales entre celdas no-fecha. Para el esquema histórico se exige el CSV original; el importador genérico CSV/XLSX sigue disponible.

## Previsión con filtros de importación

- 4.697 filas CSV tienen nombre y cuatro valores básicos numéricos dentro de los límites individuales establecidos.
- 3 filas carecen de kcal o hidratos; se excluyen.
- 1 fila tiene estado REVISAR y un flag de sodio sospechoso; se excluye aunque los valores básicos sean numéricos.
- Al aplicar estos filtros se esperan 4.696 alimentos candidatos, antes de restricciones de la base destino. No hay duplicados de nombre normalizado en las filas con datos básicos.
- Dos valores de fibra superan los 100 g/100 g; el nutriente se omite (N/D), no se corrige por conjetura.
- La fuente declarada (etiqueta Pais, que no siempre es un país y no es ISO), código de procedencia, ID original, grupo y alérgenos declarados se preservan. El nombre de la base no sustituye la procedencia.
- Retinol no equivale a vitamina A total; queda fuera del mapeo de esta versión. Zinc, tipos de grasa y colesterol no tienen campos estándar en el importador actual. Los alérgenos informados no garantizan ausencia de otros alérgenos.

## Límites

La revisión de archivos verifica estructura y consistencia básica, no la exactitud nutricional, las unidades originales de cada registro, derechos de redistribución ni la exhaustividad de sus declaraciones. Se mantiene el requisito del profesional de verificar que kcal/macros y micronutrientes siguen la convención por 100 g y contar con autorización de uso. El recuento de 4.696 es estimado mediante auditoría independiente de los archivos; queda pendiente ejecutar el importador Flutter con el CSV real y comprobar persistencia/reimportación desde el dispositivo. Las pruebas automatizadas usan filas sintéticas.

SHA-256 de las entradas revisadas:
- CSV: 3bef90abb75a70eb0343d362c7a4f122bb1f5063eee8266cde45142a9383a0aa
- XLSX: 099416007bee19451a2bacb7ae70390d43d6fc0e8d62dca9038444e554b0d4f7
