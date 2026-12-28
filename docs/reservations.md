# Reservas de deseos

El fichero firestore.rules contiene las reglas completas de luia-48689.
Antes de publicar, comparar con las reglas activas para conservar cambios de consola.
Las reglas heredadas de contacts permiten a ambos participantes escribir el
estado de la relación. En listas públicas esto permite simular la aceptación.
En listas compartidas también se exige que el propietario incluya el UID en
sharedWithContactIds. Las notas solo se pueden leer con el UID del titular.

El documento vacío indica que el deseo está reservado. En el mismo lote se
crea holders/{uid} con los tres campos privados. Al cancelar se eliminan ambos.
Se admite una reserva por elemento y lista. Las copias son independientes.
Desplegar clearItemReservation y clearListReservations antes de lanzar el cliente.

Para ejecutar las pruebas aisladas, iniciar el emulador local en una terminal

    java -jar <ruta-al-emulador.jar> --host 127.0.0.1 --port 8896 --rules firestore.rules --project_id demo-luia

En otra terminal ejecutar

    node scripts/test_reservations.cjs

Si se revoca el acceso, el titular deja de poder consultar sus notas. Las reglas
permiten que libere su reserva mediante un lote si conoce la ruta. La interfaz
solo ofrece la cancelación desde una lista accesible. El borrado de la cuenta
del titular no libera automáticamente sus reservas en listas ajenas.
