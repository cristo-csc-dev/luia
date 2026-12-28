/**
 * Import function triggers from their respective submodules:
 *
 * import {onCall} from "firebase-functions/v2/https";
 * import {onDocumentWritten} from "firebase-functions/v2/firestore";
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

import * as logger from "firebase-functions/logger";
import {getFirestore, DocumentSnapshot} from "firebase-admin/firestore";
import * as admin from "firebase-admin";
import * as functions from "firebase-functions/v1";
import {QueryDocumentSnapshot} from "firebase-functions/v1/firestore";
import * as nodemailer from "nodemailer";
import * as fs from "fs";
import * as path from "path";

// Initialize Firebase Admin SDK
admin.initializeApp();
export {deleteMyAccount} from "./delete_account";
const db = getFirestore();

// Interfaces for type safety
interface ItemData {
  imageUrl?: string;
  name: string;
  productUrl?: string;
  tags?: string[];
  linkToGlobalWishId?: string; // Campo para linkear a deseo global existente
  globalWishId?: string;
}

interface ContactRequestData {
  senderUserId: string;
  senderName?: string;
  senderEmail: string;
  recipientUserId: string;
  recipientName?: string;
  recipientEmail: string;
  message?: string;
}

interface NotificationData {
  type: string;
  title: string;
  message?: string;
  senderUserId?: string;
  senderId?: string; // From original JS, for contactAccepted notifications
  senderName?: string;
  senderEmail?: string;
  recipientUserId?: string;
  recipientName?: string;
  recipientEmail?: string;
  status: "pending" | "accepted" | "rejected";
  timestamp: admin.firestore.FieldValue;
  isRead: boolean;
}

interface ContactData {
  name?: string;
  email: string;
  createdAt: admin.firestore.FieldValue;
}

interface NormalizedTag {
  id: string;
  label: string;
}

/**
 * Normaliza etiquetas para utilizarlas como IDs estables de Firestore.
 * @param {string[] | undefined} tags Etiquetas introducidas por el usuario.
 * @return {NormalizedTag[]} Etiquetas normalizadas y sin duplicados.
 */
function normalizeTags(tags?: string[]): NormalizedTag[] {
  if (!Array.isArray(tags)) return [];

  const tagsById = new Map<string, NormalizedTag>();
  for (const value of tags) {
    if (typeof value !== "string") continue;
    const label = value.trim().replace(/\s+/g, " ");
    if (!label) continue;

    let id = label
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .toLowerCase()
      .replace(/\//g, "-")
      .replace(/\s+/g, "-")
      .slice(0, 200);
    if (id === "." || id === "..") id = `tag-${id.length}`;
    if (id) tagsById.set(id, {id, label});
  }
  return [...tagsById.values()];
}

// Escuchamos los cambios en el nivel más profundo: los ítems
export const clearItemReservation = functions.firestore
  .document("users/{userId}/wishlists/{wishlistId}/items/{itemId}")
  .onDelete(async (snapshot, context) => {
    const {userId, wishlistId, itemId} = context.params;
    if ((await snapshot.ref.get()).exists) return;
    await db.recursiveDelete(db.doc(
      `wishReservations/${userId}/lists/${wishlistId}/items/${itemId}`
    ));
  });

export const clearListReservations = functions.firestore
  .document("users/{userId}/wishlists/{wishlistId}")
  .onDelete(async (snapshot, context) => {
    const {userId, wishlistId} = context.params;
    if ((await snapshot.ref.get()).exists) return;
    await db.recursiveDelete(db.doc(
      `wishReservations/${userId}/lists/${wishlistId}`
    ));
  });

export const syncItemsToGlobalList = functions
  .runWith({maxInstances: 10})
  .firestore
  .document("users/{userId}/wishlists/{wishlistId}/items/{itemId}")
  .onWrite(
    async (
      change: functions.Change<DocumentSnapshot>,
      context: functions.EventContext
    ) => {
      logger.info("Luia: Nuevo item ${itemId} en listas");
      const {userId, wishlistId, itemId} = context.params;
      const owner = await db.collection("users").doc(userId).get();
      if (!owner.exists || owner.data()?.accountDeletionPending === true) {
        return;
      }

      // 1. Manejo de ELIMINACIÓN
      if (!change.after.exists) {
        // Obtener el globalWishId del documento eliminado
        const beforeData = change.before.data() as ItemData;
        const globalWishIdToDelete = beforeData?.linkToGlobalWishId ??
          beforeData?.globalWishId ?? itemId;
        const globalRefToDelete =
        db.collection("all_wishes_global").doc(globalWishIdToDelete);
        // Decrementar contador (nunca eliminar el documento global)
        await globalRefToDelete.update({
          sharedCount: admin.firestore.FieldValue.increment(-1),
          originalWishlistId: admin.firestore.FieldValue.delete(),
          ownerId: admin.firestore.FieldValue.delete(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        logger.info(`Luia: Deseo global ${globalWishIdToDelete} 
          contador decrementado.`);
        logger.info(`Luia: Ítem ${itemId} eliminado de 
          la lista global.`);
        return;
      }
      // 2. Manejo de CREACIÓN o ACTUALIZACIÓN
      const itemData = change.after.data() as ItemData;
      logger.info("Luia: Item data: ", itemData);
      const globalWishId = itemData.linkToGlobalWishId ??
        itemData.globalWishId ?? itemId;
      const globalRef = db.collection("all_wishes_global").doc(globalWishId);
      const tags = normalizeTags(itemData.tags);
      const previousTags = change.before.exists ?
        normalizeTags((change.before.data() as ItemData).tags) : [];
      const previousGlobalWishId = change.before.exists?
        (change.before.data() as ItemData | undefined)?.globalWishId:
        undefined;
      const isSameGlobalWish = previousGlobalWishId === globalWishId;

      // Verificar si el deseo global ya existe
      const globalDoc = await globalRef.get();
      const isNewGlobalWish = !globalDoc.exists;
      if (isNewGlobalWish) {
        // Crear nuevo deseo global
        await globalRef.set(
          {
            itemId: globalWishId,
            name: itemData.name,
            productUrl: itemData.productUrl,
            imageUrl: itemData.imageUrl,
            tags: tags.map((tag) => tag.label),
            sharedCount: 1,
            commentCount: 0,
            flattenedAt: admin.firestore.FieldValue.serverTimestamp(),
          },
          {merge: true}
        );
        logger.info(`Luia: Nuevo deseo global creado: ${globalWishId}`);
      } else if (!isSameGlobalWish) {
        await globalRef.update({
          sharedCount: admin.firestore.FieldValue.increment(1),
          name: itemData.name,
          productUrl: itemData.productUrl,
          imageUrl: itemData.imageUrl,
          tags: tags.map((tag) => tag.label),
          originalWishlistId: admin.firestore.FieldValue.delete(),
          ownerId: admin.firestore.FieldValue.delete(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        logger.info(`Luia: Deseo global existente actualizado: ${globalWishId}, 
          contador incrementado`);
      } else {
        await globalRef.set(
          {
            name: itemData.name,
            productUrl: itemData.productUrl,
            imageUrl: itemData.imageUrl,
            tags: tags.map((tag) => tag.label),
            originalWishlistId: admin.firestore.FieldValue.delete(),
            ownerId: admin.firestore.FieldValue.delete(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          },
          {merge: true}
        );
        logger.info(`Luia: Cambio de metadatos del mismo deseo global 
          detectado;  se omite el incremento de sharedCount.`);
      }

      const tagBatch = db.batch();
      const currentTagIds = new Set(tags.map((tag) => tag.id));
      const removedTagIds: string[] = [];
      for (const tag of tags) {
        const tagRef = db.collection("tags").doc(tag.id);
        const taggedWishRef = tagRef.collection("wishes").doc(globalWishId);
        tagBatch.set(tagRef, {
          name: tag.label,
          normalizedName: tag.id,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, {merge: true});
        tagBatch.set(taggedWishRef, {
          globalWishId,
          wishRef: globalRef,
          name: itemData.name,
          imageUrl: itemData.imageUrl,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, {merge: true});
      }
      for (const previousTag of previousTags) {
        if (!currentTagIds.has(previousTag.id)) {
          removedTagIds.push(previousTag.id);
          tagBatch.delete(
            db.collection("tags").doc(previousTag.id)
              .collection("wishes").doc(globalWishId)
          );
        }
      }
      await tagBatch.commit();
      await Promise.all(removedTagIds.map(async (tagId) => {
        const tagRef = db.collection("tags").doc(tagId);
        const remainingWishes = await tagRef
          .collection("wishes").limit(1).get();
        if (remainingWishes.empty) await tagRef.delete();
      }));

      const originalItemRef = db.collection("users").doc(userId)
        .collection("wishlists").doc(wishlistId)
        .collection("items").doc(itemId);

      if (!isSameGlobalWish) {
        await db.runTransaction(async (transaction) => {
          const currentOwner = await transaction.get(owner.ref);
          const currentItem = await transaction.get(originalItemRef);
          if (!currentOwner.exists || !currentItem.exists ||
              currentOwner.data()?.accountDeletionPending === true) return;
          transaction.update(originalItemRef, {
            globalWishId,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
        });
        logger.info(`Luia: Ítem ${itemId} sincronizado globalmente con ID: 
          ${globalWishId}`);
      } else {
        logger.info(`Luia: Ítem ${itemId} ya estaba sincronizado con 
          ${globalWishId}; se omite la escritura de vuelta.`);
      }
    }
  );

export const onNewContactRequest = functions
  .runWith({maxInstances: 10})
  .firestore
  .document("users/{senderUserId}/contactRequests/{recipientUserId}")
  .onCreate(
    async (snap: QueryDocumentSnapshot) => {
      const requestData = snap.data() as ContactRequestData;
      const {
        senderUserId,
        senderName,
        senderEmail,
        recipientUserId,
        recipientName,
        recipientEmail,
        message,
      } = requestData;

      const participants = await db.getAll(
        db.collection("users").doc(senderUserId),
        db.collection("users").doc(recipientUserId)
      );
      if (participants.some((user) => !user.exists ||
          user.data()?.accountDeletionPending === true)) return;

      // Use explicit type or simplified object to avoid long line length errors
      const newNotification: NotificationData = {
        type: "contactRequest",
        title: `Nueva solicitud de contacto de ${senderName || ""} (${
          senderEmail || ""
        })`,
        message: message,
        senderUserId: senderUserId,
        senderName: senderName,
        senderEmail: senderEmail,
        recipientUserId: recipientUserId,
        recipientName: recipientName,
        recipientEmail: recipientEmail,
        // status defined in interface allows "pending"
        status: "pending",
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        isRead: false,
      };

      const notificationRef = admin
        .firestore()
        .collection(`users/${recipientUserId}/notifications`);

      await notificationRef.add(newNotification);

      logger.info(
        `Luia: Notificación creada para ${recipientUserId} por ${senderUserId}`
      );
    }
  );

export const onContactRequestStatusUpdate = functions
  .runWith({maxInstances: 10})
  .firestore
  .document("users/{userId}/notifications/{notificationId}")
  .onUpdate(
    async (
      change: functions.Change<QueryDocumentSnapshot>,
      context: functions.EventContext
    ) => {
      const before = change.before.data() as NotificationData;
      const after = change.after.data() as NotificationData;

      if (after.type !== "contactRequest" || before.status === after.status) {
        return null;
      }

      const recipientId = context.params.userId;
      const senderId = after.senderUserId;
      const newStatus = after.status;

      if (!senderId) {
        logger.error(
          `Luia: ERROR: Notificación ${context.params.notificationId} ` +
          "no tiene senderUserId."
        );
        return null;
      }

      const participants = await db.getAll(
        db.collection("users").doc(senderId),
        db.collection("users").doc(recipientId)
      );
      if (participants.some((user) => !user.exists ||
          user.data()?.accountDeletionPending === true)) return null;

      const addedAt = admin.firestore.FieldValue.serverTimestamp();
      const recipientContactData: ContactData = {
        name: after.senderName,
        email: after.senderEmail || "",
        createdAt: addedAt,
      };
      const senderContactData: ContactData = {
        name: after.recipientName,
        email: after.recipientEmail || "",
        createdAt: addedAt,
      };

      if (newStatus === "accepted") {
        await Promise.all([
          admin
            .firestore()
            .doc(`users/${recipientId}/contacts/${senderId}`)
            .set(recipientContactData, {merge: true}),
          admin
            .firestore()
            .doc(`users/${senderId}/contacts/${recipientId}`)
            .set(senderContactData, {merge: true}),
        ]);

        logger.info(
          `Luia: Contactos creados (bidireccional) entre 
          ${recipientId} y ${senderId}`
        );

        const recipientContactName =
          after.recipientName || after.recipientEmail;
        const newNotification: Partial<NotificationData> = {
          type: "contactAccepted",
          title: "Solicitud de contacto aceptada",
          message: `${recipientContactName} ha aceptado tu solicitud.`,
          senderId: recipientId,
          status: "pending",
          timestamp: admin.firestore.FieldValue.serverTimestamp(),
          isRead: false,
        };

        await admin
          .firestore()
          .collection(`users/${senderId}/notifications`)
          .add(newNotification);
      }

      // Eliminar la solicitud de contacto original del remitente
      await admin
        .firestore()
        .doc(`users/${senderId}/contactRequests/${recipientId}`)
        .delete()
        .catch(() => null);

      // Eliminar la notificación procesada del receptor
      await change.after.ref.delete().catch(() => null);

      logger.info(
        `Luia: Procesada la actualización de estado a "${newStatus}" ` +
        `para la solicitud de contacto entre ${senderId} y ${recipientId}.`
      );

      return null;
    }
  );

// Configuración de Hostinger
const transporter = nodemailer.createTransport({
  host: "smtp.hostinger.com",
  port: 465,
  secure: true,
  auth: {
    user: "noresponder@luia.app", // Tu email de Hostinger
    pass: "nrspndr@L4pp", // Tu contraseña
  },
});

export const sendWelcomeEmail = functions.auth.user().onCreate(async (user) => {
  const email = user.email;
  if (!email) return null;

  try {
    // Generamos el link oficial de verificación
    const link = await admin.auth().generateEmailVerificationLink(email, {
      url: "https://luia-48689.firebaseapp.com/email-verified/",
      handleCodeInApp: false,
    });

    // ... dentro de tu función onCreate:
    const pathToHtml = path.join(__dirname, "../templates/welcome.html");
    const htmlTemplate = fs.readFileSync(pathToHtml, "utf8");

    // Reemplazas variables (como el link) usando una expresión
    // regular global para todas las ocurrencias
    const finalHtml = htmlTemplate.replace(/{{link}}/g, link);

    // Diseño del correo (Aquí puedes meter TODO el HTML/CSS que quieras)
    const mailOptions = {
      from: "noresponder@luia.app",
      to: email,
      subject: "¡Bienvenido! Activa tu cuenta",
      html: finalHtml,
    };

    await transporter.sendMail(mailOptions);
    console.log("Email enviado con éxito a:", email);
  } catch (error) {
    console.error("Error enviando email:", error);
  }
  return null;
});

/**
 * Cloud Function: sendCustomPasswordReset
 * Se invoca desde la App como una función 'onCall'
 */
export const sendCustomPasswordReset = functions
  .runWith({maxInstances: 10})
  .firestore
  .document("reset_password/{email}")
  .onUpdate(
    async (
      change: functions.Change<QueryDocumentSnapshot>,
      context: functions.EventContext
    ) => {
      const email = context.params.email;

      logger.warn(`Luia: Email ${email} recibido.`);
      const user = await admin.auth().getUserByEmail(email);
      logger.warn("Luia: Ítem encontrado.", user);
      // if (!user) {
      //   return;
      // }

      // 1. Verificación de seguridad básica
      if (!email || !email.includes("@")) {
        throw new functions.https.HttpsError(
          "invalid-argument",
          "Se requiere un correo electrónico válido."
        );
      }

      try {
        // 2. Generar el Action Link oficial de Firebase
        // Nota: 'url' es a donde quieres que se redirija
        // al usuario tras cambiar la clave (opcional)
        const link = await admin.auth().generatePasswordResetLink(email, {
          url: "https://luia-48689.firebaseapp.com/password-reset/",
          handleCodeInApp: false,
        });


        // ... dentro de tu función onCreate:
        const pathToHtml = path.join(
          __dirname,
          "../templates/resetPassword.html"
        );
        const htmlTemplate = fs.readFileSync(pathToHtml, "utf8");

        // Reemplazas variables (como el link) usando una expresión
        // regular global para todas las ocurrencias
        const finalHtml = htmlTemplate.replace(/{{link}}/g, link);

        // 5. Envío del correo
        await transporter.sendMail({
          from: "noresponder@luia.app",
          to: email,
          subject: "Restablecer contraseña en Luia",
          html: finalHtml,
        });

        return {
          success: true,
          message: "Correo enviado correctamente",
        };
      } catch (error: unknown) {
        const err = error as { code?: string; message?: string };
        console.error("Error en sendCustomPasswordReset:", err);
        // Mapeo de errores de Firebase Auth a errores de HTTPS
        if (err.code === "auth/user-not-found") {
          throw new functions.https.HttpsError(
            "not-found",
            "El usuario no existe."
          );
        }

        throw new functions.https.HttpsError(
          "internal",
          "Error al procesar la solicitud."
        );
      }
    });
