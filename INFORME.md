![image](https://github.com/user-attachments/assets/e77a48ed-64ae-474b-b634-ad82018bdcae)






# INFORME LÓGICA

El proyecto se basa en implementar un juego llamado **M2 Blocks 2048** en prolog y react. El juego permite disparar bloques a una grilla, formar patrones de bloques iguales, combinarlos, aplicar efectos como gravedad y eliminar bloques obsoletos.

Para explicar bien cómo realizamos el proyecto, y la lógica detrás de este, nos vamos a centrar en nuestras tres funciones principales, las cuales son provocadas por la interacción directa del jugador.

## **Shoot:**

Al realizar un disparo, hay diferentes cosas que ocurren, para explicarlo los separaremos en fases:

**Fase de Inserción:** Utiliza insert_number para localizar la posición válida más baja en la columna seleccionada, implementando una validación geométrica que simula la gravedad natural. Esta fase previene colocaciones ilegales y mantiene la consistencia física del tablero.

![image](https://github.com/user-attachments/assets/dc05140d-1c52-4c5c-a0e4-73ae104e2ea0)

![image](https://github.com/user-attachments/assets/2f626a9b-9805-4753-aa49-3bb93edc1755)

**Fase de Detección de Patrones y Combinaciones:** Activa process_combinations_with_gravity que ejecuta un análisis para identificar formaciones válidas recorriendo la grilla exhaustivamente (líneas, formas L, formas T), además de ser encargado de registrar los combos.

La base del procesamiento de combinaciones se basa en la detección de patrones y estos una vez detectados son procesados, todos al mismo tiempo(en el mismo tick), lo que deja momentáneamente bloques flotantes, a los cuales se les procede a aplicar gravedad. A continuación se va a explicar más en detalle como funciona esto.

**Hay 4 tipos de patrones detectables:** 

**Forma de T:**  
 ![image](https://github.com/user-attachments/assets/8be63ca4-a00e-45e8-8626-6502e1c7c60d)

**Forma de L:** 
![image](https://github.com/user-attachments/assets/6a8bc9a2-6e7e-4576-94a7-b48949bd3309)

**Forma horizontal:** 
(2 o más bloques)
![image](https://github.com/user-attachments/assets/4772c7f6-5279-4805-934a-7f44fb93eb35)

**Forma vertical:** 
(2 o más bloques)
![image](https://github.com/user-attachments/assets/cb128283-c9c3-44ab-b719-648d9a6a0eb9)

Un patrón se identifica con su tipo, el número del bloque y sus posiciones, que se representan con una lista que contiene la posición de cada bloque en cuanto a su fila y columna.

![image](https://github.com/user-attachments/assets/53d380da-4f96-4654-ae55-aa14aa4e3ebf)

En este ejemplo se ve una combinación en T de bloques 4.

El primer paso que se hace para procesar las combinaciones es encontrar los patrones válidos dentro de la grilla con el predicado find_all_valid_patterns, que utiliza el predicado findall de Prolog para encontrar todos los patrones en la grilla y devolverlos en una lista, como dentro de un T shape también hay patrones horizontales y verticales, el siguiente paso de find_all_valid_patterns es desechar los patrones de la lista cuyas posiciones se superponen con un orden de prioridad (T>L>vertical>horizontal), por lo tanto, el único patrón válido que queda es el T.

![image](https://github.com/user-attachments/assets/85494b3f-d582-4e44-b8e6-d7cdd9c68d8d)

Se utiliza una lista de patrones válidos, ya que hay casos donde puede haber más de un patrón en la grilla para combinar en diferentes lugares, y usar una lista permite combinar estos patrones simultáneamente. Un ejemplo que es relativamente común es el de dos combinaciones verticales al mismo tiempo como se ve abajo.

![image](https://github.com/user-attachments/assets/8d6ad4f3-8b5c-49c5-9087-9da0da83294b)

![image](https://github.com/user-attachments/assets/a454fd60-5a22-4b3d-bfb6-98566071d2de)

Una vez se conocen los patrones válidos, la longitud de la lista representa la cantidad de combos que se van a producir en esa iteración.

El paso siguiente es procesar las combinaciones. Este paso recibe la lista de patrones con sus posiciones y procesa uno por uno, modificando la grilla con el bloque resultante de cada combinación reemplazando los patrones, hasta tener la grilla con todas las combinaciones realizadas. Durante este proceso se mantiene una columna de prioridad (inicialmente la columna de disparo), que determina la ubicación del nuevo bloque. Esta columna de prioridad se actualiza cuando hay una combinación vertical, dirigiendo la colocación de los bloques nuevos a la columna que realizó la última combinación vertical.

Una vez realizadas las combinaciones, se aplica la gravedad con apply_upward_gravity, que toma la grilla resultante de las combinaciones, procesa cada columna, extrae sólo los valores numéricos (filtrando los espacios vacíos "-") y los posiciona al principio de su columna, dejando los espacios vacíos al final de cada columna. De esta manera simula una "gravedad invertida".

El paso final es almacenar dentro de la lista Effects el efecto resultante de las combinaciones, y el de la gravedad posterior a las combinaciones (si despues de combinar, la grilla no cambia con la gravedad, entonces el efecto de gravedad se omite de la lista). Luego se llama recursivamente a process_combinations_with_gravity para detectar nuevas combinaciones en cadena. El propósito es crear una secuencia de efectos que permiten al frontend animar paso a paso todas las transformaciones de la grilla, mostrando visualmente combinaciones -> gravedad -> nuevas combinaciones -> etc. , hasta que no se detecten mas patrones.

**Fase de Eliminación:** 
Utiliza eliminate_outdated_blocks implementa una limpieza recorriendo la grilla y removiendo bloques que ya no pertenece al rango válido actual.

![image](https://github.com/user-attachments/assets/c6f1af7a-8fb2-4867-b416-8750d475f106)                 ![image](https://github.com/user-attachments/assets/4adde53b-b3e6-4309-adb4-7899fb9d1b84)

**Fase de Efectos Cascada:** process_elimination_and_combinations maneja las reacciones en cadena, donde las eliminaciones pueden crear nuevas combinaciones.

**Fase de Notificación Contextual:** detect_range_changes_and_create_notifications detecta cuando las reglas fundamentales del juego cambian durante la partida, alterando las opciones del jugador, por ejemplo, al momento de la creación de un bloque máximo, agregando bloques extras al rango de bloques disparables.

## **Random Block:**
Este predicado es el que termina decidiendo qué bloques aparecen en la grilla dependiendo del estado actual del juego.
Genera un bloque aleatorio que es apropiado para el nivel actual.
Los bloques entre los que puede elegir dependen del bloque máximo en la grilla.
Cuando se consigue un nuevo bloque máximo, se desbloquean bloques más grandes y se eliminan bloques pequeños del rango disponible.
Esta función está implementada mediante listas de rangos predefinidos, los cuales dependen del valor del bloque máximo que entra por parámetro, siempre y cuando el bloque máximo sea menor a 16384. En caso contrario, se utiliza la función calculate_dynamic_range, la cual utiliza una iteración recursiva que se encarga de quitar el primer elemento (más pequeño) y agregar un nuevo elemento al final (último elemento × 2), tantas veces como se cumpla la condición Max >= NextThreshold.

![image](https://github.com/user-attachments/assets/6df7ebf6-00d8-4a23-a88c-1585d773614f)

## **Generate Hints:**

El sistema de hints funciona como una "interacción artificial" simulando todos los movimientos posibles para proporcionar información estratégica al jugador. Para explicar su funcionamiento, lo dividiremos en fases:

**Fase de Análisis Exhaustivo:**
Utiliza un bucle que itera por cada columna disponible (1 a NumCols), ejecutando analyze_column_shot para cada posición posible. Esta fase implementa una simulación donde cada columna es evaluada independientemente sin afectar el estado real del juego.

**Fase de Simulación Virtual:**
Para cada columna analizada, analyze_column_shot ejecuta una simulación completa de disparo llamando internamente a shoot con los mismos parámetros que usaría una jugada real. Esta simulación incluye todas las fases del disparo original: inserción, detección de patrones, combinaciones, eliminaciones y efectos cascada, pero en un escenario distinto al que ve el jugador, el cual solo existe momentáneamente para luego ser descartado.

![image](https://github.com/user-attachments/assets/1e75f784-660e-44b9-8cff-7d65c7e0f065)

**Fase de Extracción:**
Una vez completada la simulación, el sistema extrae únicamente la información estratégica relevante y descarta todos los cambios permanentes:
*HighestBlock:* Identifica el bloque de mayor valor que se crearía durante las combinaciones
*ComboCount:* Calcula el número total de combos en cadena que se producirían
*EliminatedBlocks:* Detecta qué bloques serían eliminados por alcanzar nuevos umbrales

**Fase de Garantía de Completitud:**
El método ensure_all_columns_have_hints verifica que todas las columnas tengan información disponible. Si alguna columna falló o no se realizó combinacion durante la simulación, se le asignan valores por defecto seguros (HighestBlock = bloque actual, ComboCount = 0, EliminatedBlocks = []).

**Fase de Compilación de Resultados:**
Finalmente, toda la información recopilada se estructura en formato hint(Column, hint_info(HighestBlock, ComboCount, EliminatedBlocks)), mostrando la información pertinente  al jugador para la toma de decisiones en el juego.

![image](https://github.com/user-attachments/assets/d26b24c8-3586-4512-aea6-bb4cd7f9de37)

## **Problemáticas encontradas:**
A lo largo del proyecto tuvimos múltiples problemáticas, a continuación detallaremos las que creemos más importantes:

**Combinaciones y gravedad:**
Una de las principales problemáticas que enfrentamos a lo largo del proyecto fue cómo detectar todas las combinaciones posibles que ocurren de forma simultánea. En un principio, nuestra idea era seguir únicamente el bloque lanzado, ya que suponíamos que sería el causante de las combinaciones. Sin embargo, esta estrategia fue descartada al encontrar casos en los que no funcionaba correctamente. Por ello, decidimos adoptar un enfoque distinto: recorrer toda la grilla una vez colocado el bloque, detectar todas las combinaciones simultáneas, aplicarlas y, posteriormente, ejecutar la gravedad invertida.

**Eliminación de bloques y consecuencias:**
Otra problemática con la que nos encontramos fue la eliminación de bloques como resultado de la creación de un bloque máximo. Esto generó dificultades, ya que era necesario contemplar eliminaciones que pudieran provocar nuevas combinaciones o que requirieran aplicar gravedad. Además, necesitábamos métodos que permitieran identificar qué bloques debían rastrearse en la grilla para ser eliminados. Esta situación fue resuelta mediante el uso de premisas para los casos específicos detallados en las instrucciones, y a través de un método general, elimination_threshold, encargado de manejar todos los bloques cuyo valor supera a los ejemplos provistos en las instrucciones.

## **Funcionalidades especiales:**

**Booster Bloque siguiente:** Cuando se activa se muestra el bloque del disparo siguiente, además del actual. Puede activarse en cualquier momento, pero únicamente dura 10 segundos.

**Booster Hint jugada:** Cuando se activa muestra, para cada columna, una pista del resultado del combo que se va a conseguir con cada jugada disponible. Puede activarse en cualquier momento , mostrando las pistas para la jugada actual.

![image](https://github.com/user-attachments/assets/85814a37-8e3d-4cc8-a1bf-1e4572765043)                                 ![image](https://github.com/user-attachments/assets/47246fda-3da6-409b-87df-4cec5c37eec9)

# **FRONT END**

El frontend está implementado como un componente React funcional que maneja el estado del juego y la interfaz de usuario.
Para comunicar el frontend con el backend se utiliza la interfaz PengineClient, con la cual enviamos consultas Prolog desde React.

**Mensajes Visuales:**
Tipos de notificaciones:


**Combos:** Mensajes temporales de combinaciones múltiples.


**Cambios de rango:** Notificaciones de bloques añadidos/removidos.


**Eliminaciones:** Feedback sobre bloques eliminados.

La arquitectura del frontend se caracteriza por implementar un sistema de animaciones que procesa cada efecto devuelto por Prolog de forma secuencial. Cuando el usuario realiza un disparo, el sistema actualiza la grilla paso a paso con delays de 600ms entre cada transición, lo que permite al jugador visualizar cada etapa del proceso.

El juego incorpora funcionalidades especiales, como el sistema de hints que genera predicciones para todas las columnas simultáneamente. Esta funcionalidad consulta al backend de Prolog para obtener información sobre los posibles resultados de cada disparo, mostrando un overlay visual que indica el número de combos potenciales y el bloque más alto que se puede generar en cada columna.

Otra característica es el **Booster Bloque siguiente**, que permite al jugador visualizar temporalmente el siguiente bloque durante 10 segundos. Este sistema implementa un timer que se pausa automáticamente durante las animaciones de disparo y se reanuda una vez completadas, evitando conflictos entre diferentes estados del juego.

![image](https://github.com/user-attachments/assets/ea16b4d0-ffeb-4709-896a-c3cbb9f60457)

Para esto utilizamos nextBlock y varios predicados relacionados con este. A continuación se puede ver el flujo de nextBlock.

Se genera automáticamente cada vez que se actualiza el grid
Se calcula usando Prolog: randomBlock(Grid, Block)
Se almacena en el estado pero no se muestra hasta que el usuario lo solicite

Cuando se activa nextBlock, se deben realizar ciertas validaciones: 

No debe haber un timer activo, el jugador no debe estar esperando (jugada en curso) y Next Block no debe estar ya visible
Cuando el jugador hace una jugada, se verifica si el nextBlock sigue siendo válido para el nuevo estado del grid, si este es válido, se convierte en el nuevo shootBlock. Caso contrario, se genera un nuevo bloque aleatorio.

A continuación, se puede ver el diseño gráfico final del juego:

![image](https://github.com/user-attachments/assets/13a727c0-fb76-4351-a6af-41cd2da5b36d)
