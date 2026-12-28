<?php
declare(strict_types=1);

const STORAGE = 'https://firebasestorage.googleapis.com/v0/b/luia-48689.firebasestorage.app/o';
const FORMATS = [
    'image' => ['jpg','jpeg','png','gif','webp','avif','svg','bmp'],
    'video' => ['mp4','webm','ogv','mov','m4v'],
    'html' => ['html','htm'],
    'audio' => ['mp3','wav','ogg','m4a'],
    'pdf' => ['pdf'],
];

function fetchStorage(string $url, float $deadline): string
{
    $remaining = (int)(1000 * ($deadline - microtime(true)));
    if ($remaining <= 0) throw new RuntimeException('Tiempo agotado');
    $ch = curl_init($url);
    if (PHP_OS_FAMILY === 'Windows' && defined('CURLSSLOPT_NATIVE_CA')) {
        curl_setopt($ch, CURLOPT_SSL_OPTIONS, CURLSSLOPT_NATIVE_CA);
    }
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT_MS => 2000,
        CURLOPT_TIMEOUT_MS => $remaining,
    ]);
    $body = curl_exec($ch);
    $status = curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
    if ($body === false || $status !== 200) {
        throw new RuntimeException("HTTP $status " . curl_error($ch));
    }
    return $body;
}

function latestCover(callable $read): ?array
{
    $best = null;
    $query = ['prefix' => 'index/', 'delimiter' => '/'];
    do {
        $page = json_decode($read(STORAGE . '?' . http_build_query($query)), true, 512, JSON_THROW_ON_ERROR);
        foreach ($page['items'] ?? [] as $item) {
            $name = $item['name'];
            if (!preg_match('~^index/index\.([a-zA-Z0-9]+)$~D', $name, $match)) continue;
            $base = STORAGE . '/' . rawurlencode($name);
            $meta = json_decode($read($base), true, 512, JSON_THROW_ON_ERROR);
            $date = new DateTimeImmutable($meta['updated']);
            if ($best && $date <= $best['date']) continue;
            $kind = 'download';
            foreach (FORMATS as $type => $extensions) {
                if (in_array(strtolower($match[1]), $extensions, true)) $kind = $type;
            }
            $url = $base . '?alt=media&v=' . rawurlencode($meta['generation']);
            $best = compact('date', 'kind', 'url');
        }
        $query['pageToken'] = $page['nextPageToken'] ?? null;
    } while ($query['pageToken']);
    return $best;
}

function escape(string $value): string
{
    return htmlspecialchars($value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

header('Cache-Control: no-store');
$deadline = microtime(true) + 8;
$read = fn(string $url) => fetchStorage($url, $deadline);
try {
    $cover = latestCover($read);
    $kind = $cover['kind'] ?? null;
    $src = escape($cover['url'] ?? '');
    if ($kind === 'html') $document = escape($read($cover['url']));
} catch (Throwable $error) {
    error_log('Portada Luia: ' . $error->getMessage());
    $kind = null;
}
?>
<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Luia · Menos es más</title>
<link rel="icon" href="/luia.webp">
<script>document.documentElement.classList.add('js')</script>
<style>
*{box-sizing:border-box}
body{margin:0;background:#f6f3fb;color:#311452;font:16px system-ui,sans-serif}
header{display:flex;align-items:center;justify-content:space-between;padding:14px 4vw;background:white;gap:12px}
h1{display:flex;align-items:center;gap:9px;font-size:26px;margin:0;letter-spacing:-1px}
h1 img{border-radius:11px}
a{color:#6214a4}
header a{color:white;background:#6214a4;padding:13px 20px;border-radius:28px;text-decoration:none;font-weight:600;text-align:center}
header a:hover{background:#49117a}
main{display:grid;place-items:center;min-height:calc(100dvh - 80px);padding:16px}
.js main.pending video{opacity:0;pointer-events:none}
.js main.pending{position:relative}
.loader{display:none}
.js .pending .loader{display:block;position:absolute;inset:0;margin:auto;width:80px;height:80px;background:url('/luia-loader.svg') center/contain no-repeat}
@media(prefers-reduced-motion:reduce){.js .pending .loader{background-image:url('/luia.webp');border-radius:50%;width:64px;height:64px}}
@media(prefers-reduced-motion:no-preference){video{transition:opacity .2s ease-out}}
main img,video,iframe{display:block;max-width:100%;max-height:calc(100dvh - 116px);border:0;border-radius:16px;box-shadow:0 12px 36px #30105018}
iframe{width:100%;height:calc(100dvh - 116px);background:white}
@media(max-width:520px){header a{font-size:14px;padding:12px}h1{font-size:21px;gap:4px}}
footer{display:flex;justify-content:center;flex-wrap:wrap;gap:12px 24px;padding:12px 16px 24px;font-size:14px}
</style>
</head>
<body>
<header>
<h1><img src="/luia.webp" width="42" height="42" alt="">Luia</h1>
<a href="https://app.luia.app">Iniciar sesión o crear cuenta</a>
</header>
<main<?= $kind === 'video' ? ' class="pending"' : '' ?>>
<?php if ($kind === 'image'): ?>
<img src="<?= $src ?>" alt="Portada de Luia">
<?php elseif ($kind === 'video'): ?>
<span class="loader" role="status" aria-label="Cargando vídeo"></span>
<video src="<?= $src ?>" autoplay muted playsinline controls preload="auto"></video>
<script>
(() => {
    const video = document.querySelector('main video');
    const container = video.parentElement;
    function reveal() {
        clearTimeout(timeout);
        container.classList.remove('pending');
        video.removeAttribute('inert');
    }
    function failed() {
        reveal();
        const message = document.createElement('p');
        message.setAttribute('role', 'alert');
        message.append('No se pudo cargar el vídeo. ');
        const retry = document.createElement('a');
        retry.href = location.href;
        retry.textContent = 'Volver a intentar';
        message.append(retry);
        video.replaceWith(message);
    }
    // Recuperar los controles si el navegador requiere interacción para cargar.
    const timeout = setTimeout(reveal, 12000);
    video.setAttribute('inert', '');
    video.addEventListener('error', failed, {once:true});
    video.addEventListener('loadeddata', reveal, {once:true});
    video.addEventListener('playing', reveal, {once:true});
    if (video.error) failed();
    else if (video.readyState >= 2) reveal();
})();
</script>
<?php elseif ($kind === 'audio'): ?>
<audio src="<?= $src ?>" controls></audio>
<?php elseif ($kind === 'html'): ?>
<iframe title="Portada de Luia" sandbox="allow-scripts" srcdoc="<?= $document ?>"></iframe>
<?php elseif ($kind === 'pdf'): ?>
<iframe title="Documento de Luia" src="<?= $src ?>"></iframe>
<?php elseif ($kind === 'download'): ?>
<a href="<?= $src ?>">Abrir el archivo de portada</a>
<?php else: ?>
<p>Bienvenido a Luia. Entra en la aplicación para empezar.</p>
<?php endif; ?>
</main>
<footer>
<a href="/privacy_policy.html">Privacidad</a>
<a href="/soporte.html">Soporte</a>
<a href="/home/profile/delete-account/">Eliminar cuenta</a>
</footer>
</body>
</html>
