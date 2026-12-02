# Kortinas Jesús · Web

Landing page de Kortinas Jesús, cortinas y decoración textil a medida en Teruel.

## Estructura

| Carpeta / archivo | Qué es |
| --- | --- |
| `public/index.html` | La página web. Es lo único que publica Vercel. |
| `diseno/` | Diseño original de Stitch (`code.html`, `DESIGN.md`, `screen.png`). No se publica. |
| `serve.ps1` | Servidor local para probar la web en `http://localhost:8080`. |
| `vercel.json` | Le dice a Vercel que publique la carpeta `public/`. |

## Probar en local

```powershell
powershell -ExecutionPolicy Bypass -File serve.ps1
```

En local, el formulario de presupuesto guarda cada solicitud en `solicitudes.csv` (este archivo no se sube a GitHub).

## Web publicada (Vercel)

Vercel publica automáticamente cada cambio que se sube a la rama `main`.
En la web publicada no hay servidor, así que el formulario abre WhatsApp
(978 60 82 10) con la solicitud ya escrita.
