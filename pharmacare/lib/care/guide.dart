part of 'care.dart';

const factCards = {
  'Parasetamol': (
    url: 'https://www.nhs.uk/medicines/paracetamol-for-adults/',
    what:
        'Parasetamol yetişkinlerde ağrı ve yüksek ateş için kullanılan bir etken maddedir.',
    forms:
        'Yetişkinler için tablet, kapsül ve ağızdan alınan sıvı formları bulunur.'
  ),
  'İbuprofen': (
    url: 'https://www.nhs.uk/medicines/ibuprofen-for-adults/',
    what:
        'İbuprofen, steroid içermeyen iltihap giderici ilaçlar grubunda yer alan bir ağrı kesicidir.',
    forms:
        'İbuprofenin tablet ve kapsül gibi ağızdan alınan formları ve cilde uygulanan jel formları vardır.'
  )
};
String answer(String drug, String raw) {
  final q = raw.replaceAll('İ', 'i').trim().toLowerCase().replaceAll('?', '');
  final card = factCards[drug];
  if (card != null) {
    if (['nedir', 'ne işe yarar', 'ne için kullanılır', 'hangi grupta']
        .contains(q)) return card.what;
    if (['hangi formları var', 'hangi formda', 'formları neler'].contains(q))
      return card.forms;
    if (q == 'kaynak nedir') return card.url;
  }
  return 'Bu soru için doğrulanmış yanıt yok. Doz, tedavi ve etkileşim sorularını eczacına veya hekimine yönelt.';
}

extension Guide on _Care {
  Future<void> speak(String text) async {
    try {
      await tts.stop();
      await tts.setLanguage('tr-TR');
      await tts.setSpeechRate(.44);
      await tts.speak(text);
    } catch (_) {
      say('Türkçe ses motoru kullanılamıyor.');
    }
  }

  Future<String?> recognize(BuildContext c, {bool whole = false}) async {
    final reader = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final file = await ImagePicker().pickImage(
          source: ImageSource.camera, maxWidth: 2200, imageQuality: 93);
      if (file == null) return null;
      final result =
          await reader.processImage(InputImage.fromFilePath(file.path));
      if (!c.mounted) return null;
      final lines = result.blocks
          .expand((b) => b.lines)
          .map((l) => l.text.trim())
          .where((l) => l.length >= 2)
          .toSet()
          .toList();
      if (lines.isEmpty) throw Exception();
      if (whole) return lines.join('\n');
      return await sheet<String>(
          c,
          'Kutudan ürün adını seç',
          (ctx, u) => Column(children: [
                note(
                    'Metin cihazda okundu. Seçtiğin satırı kutuyla karşılaştır ve gerekirse düzelt.'),
                for (final line in lines)
                  ListTile(
                      title: Text(line),
                      trailing: const Icon(Icons.add),
                      onTap: () => Navigator.pop(ctx, line))
              ]));
    } catch (_) {
      if (c.mounted)
        await confirm(c, 'Metin okunamadı',
            'Kamera iznini kontrol et. Kutuyu aydınlık bir yerde yeniden çek.',
            label: 'Tamam');
      return null;
    } finally {
      await reader.close();
    }
  }

  Future<void> guide([int mode = 3]) async {
    final leaflet = TextEditingController(), question = TextEditingController();
    String product = factCards.keys.first, summary = '', reply = '';
    bool waiting = false;
    await sheet<void>(context, 'İlaç rehberi', (c, u) {
      final card = factCards[product]!;
      Future<void> summarize() async {
        final text = leaflet.text.trim();
        if (text.length < 12 || text.length > 3500) {
          u(() => summary = '12–3500 karakterlik bir bölüm seç.');
          return;
        }
        if (!await confirm(c, 'Metin işleme izni',
                'Seçili metin sunucuna ve Groq’a gönderilecek. Ad, reçete, kimlik veya kişisel sağlık bilgisi paylaşma. Yalnızca genel prospektüs metni kullan.',
                label: 'Metni gönder') ||
            !c.mounted) return;
        u(() {
          waiting = true;
          summary = '';
        });
        try {
          final r = await api.post('/assistant/simplify',
              data: {'text': text, 'consent': true});
          if (c.mounted && leaflet.text.trim() == text)
            u(() => summary = r.data['summary']);
        } catch (_) {
          if (c.mounted)
            u(() =>
                summary = 'Güvenli bir özet üretilemedi. Kaynak metne başvur.');
        } finally {
          if (c.mounted) u(() => waiting = false);
        }
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (mode != 1) ...[
          note(
              'Kaynaklı soru-cevap • Yetişkinler için NHS bilgileri. Etken maddeyi kutudan kendin doğrula.'),
          Wrap(spacing: 6, children: [
            for (final s in factCards.keys)
              ChoiceChip(
                  label: Text(s),
                  selected: s == product,
                  onSelected: (_) => u(() {
                        product = s;
                        reply = '';
                        question.clear();
                      }))
          ]),
          gap,
          field(question, 'Etken maddeyle ilgili soru',
              hint: 'Ne işe yarar?',
              suffix: IconButton(
                  onPressed: () =>
                      u(() => reply = answer(product, question.text)),
                  icon: const Icon(Icons.send_outlined))),
          Wrap(spacing: 6, children: [
            for (final q in ['Nedir?', 'Hangi formları var?'])
              ActionChip(
                  label: Text(q),
                  onPressed: () => u(() {
                        question.text = q;
                        reply = answer(product, q);
                      }))
          ]),
          gap,
          Text(reply.isEmpty ? card.what : reply),
          Wrap(children: [
            TextButton.icon(
                onPressed: () => speak(reply.isEmpty ? card.what : reply),
                icon: const Icon(Icons.volume_up),
                label: const Text('Dinle')),
            TextButton(
                onPressed: () => tts.stop(), child: const Text('Durdur')),
            TextButton(
                onPressed: () => launchUrl(Uri.parse(card.url),
                    mode: LaunchMode.externalApplication),
                child: const Text('NHS kaynağı ↗'))
          ]),
        ],
        if (mode == 1) ...[
          bold('Prospektüsü oku', 21),
          gap,
          note(
              'Fotoğrafın metni cihazda çıkarılır. OCR hatalı olabilir. Metni orijinaliyle karşılaştır.'),
          TextButton.icon(
              onPressed: () async {
                final text = await recognize(c, whole: true);
                if (text != null && c.mounted)
                  u(() {
                    leaflet.text = text;
                    summary = '';
                  });
              },
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Prospektüsü tara')),
          TextField(
              controller: leaflet,
              onChanged: (_) => u(() => summary = ''),
              maxLines: 5,
              decoration: const InputDecoration(
                  hintText: 'Metin yapıştır veya kamerayla tara')),
          Wrap(children: [
            TextButton.icon(
                onPressed: () => speak(leaflet.text),
                icon: const Icon(Icons.volume_up_outlined),
                label: const Text('Orijinali dinle')),
            TextButton(onPressed: () => tts.stop(), child: const Text('Durdur'))
          ]),
          if (own?['ai'] == true)
            FilledButton(
                onPressed: waiting ? null : summarize,
                child:
                    Text(waiting ? 'Metin işleniyor…' : 'Groq ile sadeleştir'))
          else
            note('Sadeleştirme için sunucuda Groq anahtarı gerekiyor.'),
          if (summary.isNotEmpty) ...[
            gap,
            bold('Yapay zekâ çıktısı'),
            Text(summary),
            TextButton(
                onPressed: () => speak(summary),
                child: const Text('Özeti dinle'))
          ],
          gap,
          note(
              'Özet hata içerebilir. Kullanım kararları için orijinal talimatı, hekimini ve eczacını esas al. Bu ekran hiçbir planı değiştirmez.')
        ]
      ]);
    });
    await tts.stop();
  }
}
