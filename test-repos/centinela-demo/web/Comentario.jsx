// Muestra el comentario que escribió el usuario sin limpiarlo (XSS)
export default function Comentario({ texto }) {
  return <div dangerouslySetInnerHTML={{ __html: texto }} />
}
