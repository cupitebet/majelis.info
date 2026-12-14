# U077 · Spesifikasi Teknis Video: Sisa Tahap A + Tahap B (Remotion v2)

Untuk: engineer / AI coding di server Hermes · Pemilik keputusan: Bos Cupi · Disusun 14 Des 2026

Dasar: *Audit Visual Video* (8 Des), *Peta Alur* (per 11 Des), *Struktur Organisasi*.
Catatan: kode pipeline video tidak ada di repo ini, jadi nama berkas/fungsi di bawah hanya usulan.
Sesuaikan dengan struktur yang sudah ada di Hermes. **Jangan bikin kunci render kedua.**

---

## 0. Cek dulu sebelum mulai (15 menit, hanya baca)

Beberapa temuan audit 8 Des sudah ditangani hari itu juga. Pastikan dulu supaya tidak dikerjakan dua kali:

| Butir | Status menurut Peta Alur | Yang perlu dicek di server |
|---|---|---|
| Gaya lama #05/#06 (kelopak bunga, judul numpuk) | 8 Des: "Poster kini memakai Kalender Rutin / Kartu Info", jadi kemungkinan sudah keluar rotasi. Angka "30 video, terbaru 6 Des" diambil **sebelum** perubahan itu | Ada video poster bergaya lama yang dirender **sesudah** 8 Des? Kalau tidak ada, cukup kunci lewat *allowlist* (§1.1) |
| Penutup testimoni biru tua | 8 Des: "Testimoni umroh memakai huruf & warna merek" | Testimoni yang tayang sesudah 8 Des sudah pakai penutup standar? |
| Resolusi testimoni 720×1280 | Belum ditangani: gerbang hanya mengecek "tegak", tidak mengecek ukuran | Kerjakan (§1.4) |
| Durasi | Gerbang masih 4–300 dtk | Kerjakan (§1.2) |
| "BELUM DIUMUMKAN" | Sumbernya Layar Terbagi, sudah pensiun | Tetap pasang saringan umum (§1.3) |

---

## 1. Sisa Tahap A: Gerbang Mutu v2

Gerbang dibagi dua: **sebelum render** (murah: tolak sebelum CPU terbuang) dan **sesudah render** (cek berkas jadi).
Video yang gagal tetap ditahan + kabar Telegram, seperti sekarang.

### 1.1 Allowlist gaya (bukan blacklist)

```ts
// gate/allowlist.ts
export const GAYA_AKTIF = {
  poster:   ['kartu_info', 'kalender_rutin', 'poster_v2'],
  info:     ['malam_ini', 'jadwal_pekan', 'artikel_kartu', 'edukasi', 'jadwal_v2'],
  cerita:   ['bercerita'],
  testi:    ['testimoni_kingmalik'],
  resmi:    ['majelis_resmi_kalender'],
} as const;
// Gaya di luar daftar = DITOLAK, termasuk gaya lama, kinetik, layar_terbagi,
// dan gaya baru yang lupa didaftarkan. Menambah gaya = sengaja, lewat satu baris di sini.
```

### 1.2 Batas durasi per jalur

| Jalur | Min | Maks | Sekarang |
|---|---|---|---|
| Short poster (semua gaya) | 8 dtk | **20 dtk** | 13–34 |
| Malam Ini, Jadwal Pekan Ini, Artikel Kartu, Edukasi | 15 dtk | **45 dtk** | 50–71 |
| Bercerita, Testimoni, Majelis Resmi | 4 dtk | 300 dtk (tetap) | diputuskan di Tahap C |

**Penting:** jangan hanya menolak di ujung. Video 60 dtk yang ditolak sesudah render = 1 slot kunci render terbuang
dan Malam Ini bisa tidak tayang. Pasang **anggaran kata sebelum render**:

```ts
// Ukur dulu kecepatan Fish Audio "Narator Senior" 1,2× dari 10 video terakhir:
// kps = jumlah_kata_narasi / durasi_audio. Simpan sebagai konstanta.
const KPS = 2.6; // CONTOH, ganti dengan hasil ukur
const anggaranKata = (maksDetik: number, cadanganDetik = 5) =>
  Math.floor((maksDetik - cadanganDetik) * KPS); // 45 dtk → ±104 kata
```

Naskah di atas anggaran → kembali ke penyusun naskah (potong item, bukan potong kalimat di tengah).

### 1.3 Saringan teks cacat (sebelum render, atas semua string di props)

```ts
const TEKS_TERLARANG = [
  /BELUM\s+DIUMUMKAN/i, /\bTBA\b/i, /\bTBD\b/i,
  /\bundefined\b/, /\bnull\b/, /\bNaN\b/,
  /…/, /\.\.\.\s*$/,              // judul/alamat terpotong
  /follow untuk jadwal harian/i,       // penutup lama
];
// Field kosong = jangan ditampilkan (komponen menyembunyikan barisnya),
// BUKAN diisi kata pengganti.
```

Akar masalah judul terpotong adalah CSS `text-overflow: ellipsis`. Di v2 judul **dikecilkan sampai muat** (§2.3).
Kalau sudah di ukuran minimum tetap tidak muat → tolak, minta judul pendek (manusia atau LLM + validator), jangan dipotong.

### 1.4 Testimoni King Malik: ukuran & penutup

720×1280 sudah 9:16, jadi cukup diskalakan (tanpa pad). Perlu diingat: upscale tidak menambah ketajaman,
tujuannya hanya seragam di gerbang dan di pemrosesan platform.

```bash
# 1) buang penutup lama (bila masih ada): cari potongan adegan di 8 dtk terakhir
ffmpeg -sseof -8 -i in.mp4 -vf "select='gt(scene,0.35)',showinfo" -f null - 2>&1 | grep pts_time
# 2) skala + gabung penutup standar yang SUDAH dirender sekali (aset tetap, outro_standar_1080.mp4)
ffmpeg -i in_trim.mp4 -i outro_standar_1080.mp4 -filter_complex \
 "[0:v]scale=1080:1920:flags=lanczos,fps=30,setsar=1[v0];[1:v]fps=30,setsar=1[v1];\
  [0:a]aresample=48000[a0];[1:a]aresample=48000[a1];\
  [v0][a0][v1][a1]concat=n=2:v=1:a=1[v][a]" \
 -map "[v]" -map "[a]" -c:v libx264 -crf 20 -preset veryfast -pix_fmt yuv420p -c:a aac out.mp4
# 3) baru masuk penyamaan −14 LUFS yang sudah ada
```

### 1.5 Cek sesudah render (tambahan dari gerbang 8 Des)

| Cek | Cara | Ambang |
|---|---|---|
| Ukuran | `ffprobe -show_streams` | tepat 1080×1920, `yuv420p` |
| Durasi | ffprobe | tabel §1.2 |
| Kenyaringan | sudah ada (ebur128) | −14 ±1 LUFS, *true peak* ≤ −1 dBTP |
| **Bingkai pertama tidak kosong** | ambil frame 0 → `sharp(png).stats()` | simpangan baku luma ≥ 15 **dan** rata-rata ≥ 12 (bukan hitam/polos) |
| Suara mulai cepat | `silencedetect=n=-40dB:d=0.3` di 1 dtk pertama | narasi/musik mulai ≤ 0,4 dtk |

```bash
ffmpeg -v error -i out.mp4 -vf "select=eq(n\,0)" -vframes 1 /tmp/f0.png
```

### 1.6 Sakelar

`VIDEO_GATE_V2=on|bayangan|off`. Mode **bayangan** 2 hari dulu: hanya mencatat "akan ditolak" ke log + ringkasan
Telegram, tidak menahan. Kalau ternyata 80% video Malam Ini akan tertolak karena durasi, perbaiki penyusun naskahnya
dulu sebelum gerbang dinyalakan.

---

## 2. Tahap B: Dua Templat Remotion v2

### 2.1 Prinsip

1. **Dasarnya templat yang sudah jalan** (Malam Ini / Jadwal Pekan: hijau-krem-emas, Poppins). Ini evolusi, bukan sistem baru.
2. **Ringan di CPU**: hanya `transform` dan `opacity` yang dianimasikan. Dilarang: CSS `filter: blur()` beranimasi,
   `box-shadow` beranimasi, `backdrop-filter`, WebGL/three.js, Lottie berat, video latar.
3. **Kerja berat dipindah ke sebelum render** (sekali, pakai `sharp`/ffmpeg): resize poster, latar buram, potong wajah dari poster.
4. **Narasi per segmen**: tiap bagian (hook, tiap acara, penutup) dibuat satu berkas suara sendiri. Durasi tiap segmen
   = durasi adegannya. Sinkron pasti, takarir tidak perlu Whisper, durasi total dihitung, bukan ditebak.
5. **Teks untuk jalur jadwal disusun kode, bukan LLM.** Data acara dirangkai dengan templat kalimat. LLM paling jauh
   memilih *variasi* kalimat dari daftar tetap.

### 2.2 Struktur proyek

```
video-v2/
  src/Root.tsx                    # daftar Composition + calculateMetadata
  src/tokens.ts                   # warna, huruf, zona aman
  src/schema.ts                   # zod: props Poster & Jadwal
  src/fonts.ts                    # loadFont lokal (tanpa unduh Google Fonts saat render)
  src/components/
    SafeArea.tsx  FitTitle.tsx  GoldBadge.tsx  GeoPattern.tsx
    KenBurns.tsx  InfoCard.tsx  CaptionTrack.tsx  OutroStandar.tsx
  src/compositions/PosterAcaraV2.tsx  JadwalV2.tsx
  prepare/prepare-assets.ts       # sharp: resize poster, latar buram, crop
  prepare/narasi.ts               # susun kalimat per segmen + panggil Fish Audio per segmen
  render/build-bundle.ts          # bundle() SEKALI saat deploy
  render/render-v2.ts             # selectComposition + renderMedia, di dalam kunci render lama
```

### 2.3 Token & komponen bersama

```ts
// src/tokens.ts
export const W = 1080, H = 1920, FPS = 30;
export const WARNA = {
  hijauTua: '#0F3D2E', hijau: '#1E5A44', krem: '#F5EBDD', emas: '#C9A227', teks: '#1B1B1B',
}; // SAMAKAN dengan templat Malam Ini yang sekarang; nilai di sini hanya contoh
// Zona aman TikTok/Reels/Shorts (tombol & takarir platform):
export const AMAN = { atas: 200, bawah: 440, kiri: 64, kanan: 150 };
```

```tsx
// src/components/FitTitle.tsx: judul 1–2 baris, dikecilkan sampai muat, TIDAK PERNAH elipsis
import {measureText} from '@remotion/layout-utils';
export function fitLines(text: string, lebar: number, maks = 2, besar = 88, kecil = 52) {
  for (let size = besar; size >= kecil; size -= 2) {
    const baris: string[] = []; let kini = '';
    for (const kata of text.split(/\s+/)) {
      const coba = kini ? `${kini} ${kata}` : kata;
      const w = measureText({text: coba, fontFamily: 'Poppins', fontSize: size, fontWeight: '700'}).width;
      if (w <= lebar) kini = coba; else { baris.push(kini); kini = kata; }
    }
    baris.push(kini);
    if (baris.length <= maks && baris.every(Boolean)) return {size, baris};
  }
  return null; // tidak muat → calculateMetadata melempar galat → gerbang menolak
}
```

`calculateMetadata` berjalan di browser saat `selectComposition`, jadi muat huruf (`loadFont`) dan panggil `fitLines` di
sana. Bila `null`, `throw new Error('JUDUL_TIDAK_MUAT')` → render tidak pernah dimulai.

```tsx
// src/components/GeoPattern.tsx: motif geometris, murah: satu SVG ubin + translate
export const GeoPattern: React.FC<{opacity?: number}> = ({opacity = 0.07}) => {
  const f = useCurrentFrame();
  return (
    <AbsoluteFill style={{
      backgroundImage: `url(${staticFile('motif/ubin-8.svg')})`, backgroundSize: '180px 180px',
      opacity, transform: `translate3d(0, ${-(f * 0.4) % 180}px, 0)`, // jangan pakai filter
    }}/>
  );
};
```

```tsx
// src/components/KenBurns.tsx: zoom halus, gambar SUDAH di-resize ke lebar 1080 oleh prepare-assets
export const KenBurns: React.FC<{src: string; dari?: number; ke?: number; fokus?: {x: number; y: number}}> =
  ({src, dari = 1.0, ke = 1.08, fokus = {x: 0.5, y: 0.45}}) => {
  const f = useCurrentFrame(); const {durationInFrames} = useVideoConfig();
  const s = interpolate(f, [0, durationInFrames], [dari, ke], {extrapolateRight: 'clamp'});
  return <Img src={src} style={{width: '100%', height: '100%', objectFit: 'contain',
    transformOrigin: `${fokus.x * 100}% ${fokus.y * 100}%`, transform: `scale(${s})`}}/>;
};
```

`GoldBadge`: muncul **sudah terlihat di frame 0** (opacity 1, skala `spring` 0,92→1). Tidak ada pudar dari kosong.
`OutroStandar`: 2,5 dtk, teks persis "Ajak keluarga & sahabat hadir · majelis.info · WA 0899-9150-143", diambil dari
**sumber fakta pagi** (nomor WA jangan ditulis tangan di templat).

### 2.4 Templat 1: `PosterAcaraV2` (ganti Kartu Info & Kalender Rutin)

Dasarnya Kartu Info (tontonan YouTube tertinggi, walau baru 3 video). Yang diperbaiki: bingkai pertama.

```ts
// src/schema.ts
const bersih = (s: string) => !/BELUM\s+DIUMUMKAN|…|\.\.\.$|\bTBA\b/i.test(s);
export const posterSchema = z.object({
  sumberId: z.string().min(1),                 // id acara di sumber fakta, WAJIB
  posterSrc: z.string(), bgSrc: z.string(),    // hasil prepare-assets
  judul: z.string().min(3).max(90).refine(bersih),
  penceramah: z.string().refine(bersih).nullable(), // null = baris disembunyikan
  hariTanggal: z.string(),                     // "Kamis, 18 Des": dibentuk KODE dari tanggal acara
  jam: z.string().nullable(),
  lokasi: z.string().max(80).refine(bersih), kota: z.string(),
  rutin: z.object({pola: z.string()}).nullable(), // isi → badge "TIAP KAMIS"
  fokus: z.array(z.object({x: z.number(), y: z.number()})).max(3).default([]),
  narasiSegmen: z.array(z.object({src: z.string(), detik: z.number(), teks: z.string()})).max(3),
  musikSrc: z.string().nullable(),
});
```

Garis waktu @30 fps (bawaan 16 dtk, maks 20 dtk):

| Frame | Detik | Isi |
|---|---|---|
| 0–44 | 0–1,5 | **Hook.** Poster utuh (`contain`) di atas latar buram (gambar jadi dari `sharp`, bukan CSS blur), zoom 1,00→1,03. Badge emas "KAMIS 18 DES · BEKASI" (atau "TIAP KAMIS · BEKASI" untuk rutin) **terlihat sejak frame 0**, di zona aman atas. |
| 45–329 | 1,5–11 | Ken Burns menyusuri maks 3 titik fokus (judul poster → wajah penceramah dari poster → info), tiap titik ±3 dtk, transisi `spring`. Tanpa titik fokus: zoom tengah 1,03→1,12. Motif geometris opacity 0,07. |
| 330–404 | 11–13,5 | Kartu krem naik dari bawah, poster tetap di belakang dengan lapisan hitam 45% (div, bukan filter). Baris muncul bergiliran tiap 5 frame: judul (FitTitle) · penceramah · hari/jam · lokasi. Baris yang `null` tidak tampil. |
| 405–479 | 13,5–16 | `OutroStandar` |

Narasi opsional (gaya Kartu Info sekarang tanpa narasi). Bila dipakai, maks 3 segmen, disusun kode:
`"{hariTanggal}, {judul} bersama {penceramah} di {lokasi}."`. Musik tetap disamakan ke −14 LUFS di gerbang.

### 2.5 Templat 2: `JadwalV2` (Malam Ini & Pekan Ini)

```ts
export const jadwalSchema = z.object({
  mode: z.enum(['malam_ini', 'pekan_ini']),
  kota: z.string(), rentangTanggal: z.string(),
  items: z.array(z.object({
    sumberId: z.string(), judul: z.string().refine(bersih), penceramah: z.string().nullable(),
    jam: z.string().nullable(), lokasi: z.string().refine(bersih), hari: z.string().nullable(),
    posterSrc: z.string().nullable(), adaPosterTerverifikasi: z.boolean(),
  })).min(3),                         // aturan lama: < 3 acara = video batal
  sorotIndex: z.number().int(),       // dipilih KODE, lihat di bawah
  sisaLainnya: z.number().int(),      // "+N acara lain di majelis.info"
  narasiSegmen: z.array(z.object({src: z.string(), detik: z.number(), teks: z.string()})),
});
```

**Pemilihan acara sorotan oleh kode, bukan LLM** (LLM menilai "acara besar" = celah ngarang):
1. punya poster terverifikasi, 2. penceramah ada di Halaman Tokoh, 3. ditandai Akbar/Featured di data,
4. jam mulai paling awal. Ambil skor tertinggi; seri → paling awal.

Batas isi: **Malam Ini maks 7 acara** (aturan sekarang). **Pekan Ini maks 10**, sisanya jadi baris "+N acara lain".

Garis waktu (durasi dihitung `calculateMetadata` dari jumlah durasi segmen narasi, maks 45 dtk):

| Segmen | Durasi | Isi layar | Narasi (disusun kode) |
|---|---|---|---|
| Hook | 0–1,5 dtk (visual), narasi ≤2,5 dtk | Poster acara sorotan **langsung penuh di frame 0** + judul besar "7 PENGAJIAN MALAM INI · JAKARTA". Angka dihitung dari `items.length`. | `"Malam ini ada {n} pengajian di {kota}."` |
| Sorotan | 4–5 dtk | Kartu krem: judul, penceramah, jam, lokasi acara sorotan | `"Salah satunya {judul} bersama {penceramah}, pukul {jam}, di {lokasi}."` |
| Daftar | ±3 dtk per acara | Halaman 3 baris; baris yang sedang dibacakan disorot emas, baris lain redup. Ganti halaman tiap 3 acara (geser 8 frame). | `"{jam}, {judul} di {lokasi}."` (penceramah bila ada) |
| Ajakan | 2 dtk | "+N acara lain" bila ada | `"Daftar lengkapnya di majelis.info."` |
| Penutup | 2,5 dtk | `OutroStandar` | (tanpa narasi / sesuai penutup seragam) |

Hitungan kasar Malam Ini 7 acara: 2,5 + 5 + 6×3 + 2 + 2,5 = **30 dtk** (sekarang 65 dtk).
Pekan Ini 10 acara: 2,5 + 5 + 9×3 + 2 + 2,5 = **39 dtk**.
Bila hasil ukur KPS membuat segmen melebihi 45 dtk total: kurangi jumlah acara yang dibacakan (sisanya ke "+N"), jangan
mempercepat suara.

**Takarir terbakar (`CaptionTrack`)**: karena teks dan durasi tiap segmen sudah diketahui, pecah teks segmen jadi
potongan ≤5 kata, waktu dibagi sebanding jumlah huruf. Posisi di atas zona aman bawah (y ≈ 1920−440−160). Tidak perlu Whisper.

### 2.6 Pagar "jangan ngarang" untuk hook & narasi

Pakai ulang validator gaya Bercerita (yang sudah menolak angka/nama/teks Arab yang tidak ada di artikel), ditambah:

```ts
// prepare/narasi-guard.ts
// KATA_UMUM: kata biasa yang bisa berhuruf kapital di awal kalimat (Malam, Salah, Daftar, Pukul, ...)
export function cekNarasi(teks: string, data: {items: Item[]; kota: string}) {
  const diizinkan = new Set<string>([
    String(data.items.length), data.kota,
    ...data.items.flatMap(i => [i.judul, i.penceramah ?? '', i.lokasi, i.jam ?? '', i.hari ?? '']),
  ].flatMap(s => s.toLowerCase().split(/\s+/)));
  const angka = teks.match(/\d+([.,:]\d+)?/g) ?? [];
  const namaDiri = teks.match(/\b[A-Z][a-z]+(?:\s+[A-Z][a-z]+)*/g) ?? [];
  const asing = [...angka, ...namaDiri.flatMap(n => n.toLowerCase().split(/\s+/))]
    .filter(t => !diizinkan.has(t.toLowerCase()) && !KATA_UMUM.has(t.toLowerCase()));
  const lebay = /terbesar|paling|ribuan|puluhan ribu|wajib hadir|gratis|terakhir kali|langka/i.test(teks);
  return {lolos: asing.length === 0 && !lebay, asing, lebay};
}
// "gratis" hanya boleh bila field data menyatakannya; ubah regex jadi bersyarat bila perlu.
```

Untuk jalur jadwal, narasi 100% templat kode sehingga validator ini hanya jaring pengaman. Untuk Artikel/Edukasi
(yang tetap ditulis LLM), hook wajib lolos validator yang sama terhadap isi artikel.

### 2.7 Aturan gambar per jalur (agar tidak bertabrakan dengan SOP)

| Jalur | Boleh | Tidak boleh |
|---|---|---|
| Poster Acara, Jadwal | Poster asli dari panitia (termasuk wajah penceramah **yang ada di poster itu**), foto dari Halaman Tokoh yang bersumber | Foto penceramah dari pencarian internet; wajah akhwat tanpa stiker (SOP Ishaq tetap berlaku pada poster) |
| Artikel, Edukasi, Bercerita, Kisah Ulama | Ornamen, arsitektur masjid, suasana tanpa wajah, ikon garis (aturan 2 Des & 21 Nov tetap) | Makhluk bernyawa, wajah, mushaf/kaligrafi sebagai latar |

Masalah Bercerita ("layar cuaca" untuk "adu domba") adalah **relevansi**, bukan wajah. Pencarian kata kunci Pexels
tidak bisa diandalkan untuk tema abstrak. Usul: pustaka latar kurasi ±40 gambar bertanda tema (masjid, malam, jalan,
pasar, buku, langit) dipilih kode dari kategori artikel; Pexels hanya cadangan dengan cek wajah yang sudah ada.

---

## 3. Render di VPS 2 CPU / 3,7 GB

Remotion sudah dipakai untuk Malam Ini/Jadwal/Artikel/Edukasi, jadi **patokannya adalah waktu render templat sekarang**,
bukan angka mutlak. Video v2 lebih pendek (30–39 dtk vs 65–71 dtk), jadi kalau efeknya dijaga ringan, total waktu render
bisa malah turun.

```ts
// render/build-bundle.ts: jalankan SEKALI saat deploy, bukan tiap render (hemat ±1 menit + ratusan MB)
const serveUrl = await bundle({entryPoint: 'src/index.ts'});
// simpan path ke /var/lib/majelis/remotion-v2-bundle

// render/render-v2.ts: dipanggil DI DALAM kunci render yang sudah ada
const composition = await selectComposition({serveUrl, id, inputProps}); // gagal di sini = gerbang menolak
await renderMedia({
  composition, serveUrl, inputProps, codec: 'h264', outputLocation: out,
  concurrency: 1,                 // uji 1 vs 2; ambil yang memori puncaknya aman
  imageFormat: 'jpeg', jpegQuality: 80,
  crf: 20, x264Preset: 'veryfast', pixelFormat: 'yuv420p',
  timeoutInMilliseconds: 60_000,
  offthreadVideoCacheSizeInBytes: 256 * 1024 * 1024,
});
```

Lindungi bot WA (Baileys) dari render: jalankan proses render dengan prioritas rendah dan batas memori, misalnya

```bash
systemd-run --scope -p MemoryMax=2300M -p CPUWeight=40 nice -n 10 ionice -c3 node render/render-v2.js ...
```

### 3.1 Uji beban (wajib sebelum sampel dikirim ke Bos)

Render data hari yang sama dengan templat lama dan v2, masing-masing 3 kali.
Catat: waktu dinding, memori puncak cgroup (`memory.peak` dari scope), swap, dan apakah detak WA sempat telat.

| Lolos bila | Ambang |
|---|---|
| Waktu render v2 | ≤ 1,2× waktu templat lama untuk data yang sama |
| Memori puncak | ≤ 2,3 GB, swap 0 |
| Detak WA | tidak ada celah > 2 menit selama render |

Gagal → turunkan bertahap: (1) matikan zoom berlapis/parallax, (2) motif jadi diam, (3) `concurrency: 1`,
(4) `jpegQuality: 70`. Jangan render di 720p lalu di-upscale (kualitas turun, dan gerbang §1.5 meminta 1080 asli).

### 3.2 Pengaman jadwal

- Malam Ini dirender 14.00 dan tayang otomatis 16.30 bila tidak ditolak. Bila render v2 gagal atau ditolak gerbang →
  **otomatis render templat lama** supaya Malam Ini tidak pernah kosong. Catat ke Telegram.
- Sakelar: `VIDEO_V2=off|sampel|ab|on`. Bawaan `sampel`.

---

## 4. Urutan kerja & evaluasi

| Kapan | Apa | Catatan |
|---|---|---|
| Sekarang | §0 cek, lalu §1 gerbang v2 dalam mode **bayangan** 2 hari | Tidak mengubah video yang tayang |
| ±16–17 Des | Gerbang v2 **on** | Sesudah penyusun naskah Malam Ini/Jadwal muat di anggaran kata |
| Sebelum 22 Des | `VIDEO_V2=sampel`: 3 sampel tiap templat dari data hari itu, **tidak ditayangkan**, dikirim ke Bos | Sesuai opsi B audit 8 Des |
| ±22 Des | Evaluasi tonton pasca-8 Des (sudah terjadwal) | **Jangan tayangkan v2 sebelum ini**, supaya angka pasca-8 Des tidak tercampur |
| Bila Bos setuju | `VIDEO_V2=ab`: Poster bergantian per video, Malam Ini bergantian per tanggal ganjil/genap | Label gaya `poster_v2` / `jadwal_v2` wajib dikenali pencatat tonton Rayyan (06.10 & 09.58) |
| ±2 pekan kemudian | Bandingkan median tontonan 48 jam, ≥8 video per kelompok per jalur. Bila tersedia, juga rata-rata durasi tonton | Libur akhir tahun berlaku sama untuk kedua kelompok karena bergantian, jadi tetap adil |

Tahap C (Bercerita, Edukasi, Testimoni dipadatkan) baru diputuskan dari angka A/B ini.

---

## 5. Definisi selesai

- [ ] §0 terjawab dan dicatat di buku catatan bersama
- [ ] Gerbang v2: allowlist, durasi per jalur, anggaran kata, saringan teks, bingkai pertama, 1080×1920
- [ ] Testimoni keluar 1080×1920 dengan penutup standar
- [ ] `PosterAcaraV2` & `JadwalV2` lolos uji beban §3.1
- [ ] 3 sampel per templat dikirim ke Bos sebelum 22 Des, tidak ada yang tayang
- [ ] Jalan mundur ke templat lama teruji (matikan paksa render v2 sekali, pastikan Malam Ini tetap terkirim)
- [ ] Lisensi Remotion dicek ulang (gratis untuk perorangan & perusahaan kecil; pastikan Majelis.info masih masuk syaratnya)
