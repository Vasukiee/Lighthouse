# La Nenia, da capo

Figure e suoni della Nenia si rifanno così. Servono Blender 5.3, fluidsynth, ffmpeg, numpy e Pillow. Niente è preso da fuori, tranne il
banco di strumenti di cui parla `tools/disco.py`.

1. **Le rese**, in cartelle a scelta. `calcola.sh` sorveglia Blender: se la scheda grafica si blocca, lo ferma e riprende da dov'era.
   Argomenti di `definitive.py`: movimento, cartella, parte, quante parti, da, a (ventiquattresimi di secondo).
   - `calcola.sh definitive.py PASSO moto PASSO 0 1 0 112`, il passo e la testa che scatta
   - `calcola.sh definitive.py CANTO moto CANTO 0 1 112 214`, il canto
   - `calcola.sh definitive.py SPEZZATA moto SPEZZATA 0 1 228 250`, il canto interrotto
   - `calcola.sh definitive.py FINE fine FINE 0 1 0 1`, la fine
   - `calcola.sh velati.py VELATI uomo VELATI definitive`, e lo stesso con `granchio` e `cane`
2. **I fogli:** `python3 tools/nenia_figure.py PASSO CANTO SPEZZATA FINE VELATI`, poi un import del progetto.
3. **La musica:** `giostra_intera.py CARTELLA calma`, poi `piena` e `fine`; infine `per_il_gioco.py CARTELLA game/audio`.
4. **Il verso con cui arriva:** `verso.py game/audio`.

Le pose sono in `scatti.py` (`MOVES`), da cui `definitive.py` prende gli stessi tempi. Il viso è in `viso.py`.
