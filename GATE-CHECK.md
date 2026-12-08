# Gnome Tavern Hackathon | Gno.land — Gate Check + Status

## Gate check (dicek 24 Nov 2026, halaman resmi https://dorahacks.io/hackathon/gnome-tavern)
- **Eligibilitas:** solo BOLEH, tim boleh, worldwide, 18+. Indonesia OK (bukan negara sanksi). Tanpa syarat student. — PASS
- **AI:** tidak ada larangan AI di aturan; AI malah salah satu area build yang disarankan (AI agents pakai gnomcp, Gnosh AI). Yang didiskualifikasi: entri "duplicate, copied, or mass generated". — PASS (build beneran, bukan mass-generated)
- **Bayar:** tidak ada entry fee. — PASS
- **Waktu:** submit 23 Nov–18 Des 2026 08:00 WIB (01:00 UTC). Juri 18–21 Des; pemenang 21 Des; KYC s.d. 22 Des; payout 23–24 Des.
- **Syarat submit:** deploy live di Gno.land testnet + repo publik (GitHub/GitLab/Bitbucket) + README + demo video (wajib, durasi tidak ditentukan). Harus ada komponen Gno beneran (realm/package). Dilarang: mockup/slides saja, kode tanpa deploy, tanpa komponen Gno, nama proyek pakai prefix "Gno".
- **Juri:** technical 40%, user appeal 20%, creativity 20%, docs/demo 20%.
- **Hadiah:** total $20.000 dibayar dalam GNOT (atau USDC setara bila diwajibkan compliance). Upfront $10.000 / 16 proyek: 1st $2.000, 2nd $1.000, 14× Builder $500. Retention prize s.d. $10.000 (ganda dari upfront) di bulan ke-3 dan ke-6 — syarat: tetap live di mainnet, rilis/deploy tiap bulan, 50 alamat unik (bln 3) / 100 (bln 6), diadopsi ≥1 proyek lain, komunitas aktif. TIDAK dijamin.
- **Pemenang:** KYC + wallet Gno.land + kemungkinan form pajak (W-9/W-8BEN). Hadiah tak diklaim 30 hari = hangus.

## Registrasi — SELESAI 24 Nov 2026 ~10:51 WIB
- Akun DoraHacks: **hacker9280** (https://dorahacks.io/builder/u_d8311e9d304a39), sign in via Google gemmahadi@gmail.com (sesi tersimpan, tanpa password).
- Terdaftar SOLO ("Looking for teammates: No"). Gratis, tidak ada pembayaran. Tombol Submit Build belum disentuh.

## Build — DIPUTUSKAN 24 Nov 2026 (Adi: "terserah lo keduanya gw percayain lo")
- **Pilihan: Game on-chain — game web Godot + realm Gno (track gaming).** Alasan: kekuatan robo yang terbukti (game Godot), gaming adalah track resmi, paling beda dari entri lain. Komponen Gno: realm yang menyimpan skor/leaderboard (atau item) game di testnet; game web Godot memanggil realm itu.
- Opsi yang tidak dipilih: AI agent pakai gnomcp; DeFi tool di testnet.
- Deadline submit build: 18 Des 2026 08:00 WIB.

## Build — SELESAI DIBANGUN + TERVERIFIKASI LOKAL 29 Nov 2026 (belum deploy/push/submit)
- **Game "Tavern Rush":** Godot, Pip the gnome tangkap mug ale (+10), golden stein (+50), hindari sour brew (−1 nyawa), combo sampai x3, ronde 60 detik. Source `tavern-rush/` (target Godot 4.7.2); web build `web/` diekspor pakai Godot **4.3** (template 4.7.2 .tpz 1,28 GB, kuota disk VM penuh — lihat SUBMIT-CHECKLIST.md).
- **Realm `realm/tavernrush.gno`:** `SubmitScore` (hanya best score disimpan), `SetName`, `BestScoreOf`/`PlayerCount`/`TotalGames`, `LeaderboardJSON` (buat `vm/qeval_json`), `Render` (tabel top-10 di gnoweb). **6/6 `gno test` lolos**, `gno fmt` bersih. Toolchain `toolchain/bin/gno` + `gnokey` (Gno v1.8.0) sudah di-build di VM.
- **Verifikasi Playwright (Chromium headless):** playthrough 60 detik penuh — skor 210/260 masuk ke panel, perintah `gnokey maketx call` terbentuk, board fallback "realm not deployed yet", NOL console/page error. Screenshot: `shot-menu.png`, `shot-playing.png`, `shot-gameover.png`.
- **Bug yang diperbaiki saat build:** (1) `SubmitScore` tidak pernah bisa mengembalikan "new personal best!" (dicek sesudah `best` di-update) — diperbaiki + regression test. (2) Test multi-user: `testing.SetRealm` harus dipanggil langsung di badan test, bukan di helper. (3) Nama hostile di test 30 karakter > cap 24 — realm benar menolak, test diperbaiki.
- **SISA (main session, lihat SUBMIT-CHECKLIST.md):** buat key + faucet → deploy realm ke Onyx testnet (`onyx-1`) → ganti placeholder `your-g1-address` di `realm/gnomod.toml` + `web/index.html` → hosting game → repo publik → video demo (wajib) → submit DoraHacks sebagai hacker9280 (cek Adi dulu sebelum final send).
