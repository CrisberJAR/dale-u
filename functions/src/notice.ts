/**
 * Aviso del panadero a un comprador. Las reglas ya revisaron que esté
 * vinculado y el largo del texto; aquí solo se decide si toca notificar.
 */

type Doc = Record<string, unknown> | undefined;

/** Título y texto de la notificación, o null si no hay aviso nuevo. */
export function noticeToPush(before: Doc, after: Doc): { title: string; body: string } | null {
  if (!after || after.seen === true) return null;
  // Reescritura del mismo aviso: ya se notificó.
  if (before && before.createdAt === after.createdAt) return null;
  const body = typeof after.body === "string" ? after.body.trim() : "";
  if (!body) return null;
  const name = typeof after.vendorName === "string" ? after.vendorName.trim() : "";
  return { title: `${name || "Tu panadero"} avisa`, body };
}
