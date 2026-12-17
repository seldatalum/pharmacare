part of 'care.dart';

class ScanView extends StatefulWidget {
  const ScanView({super.key});
  @override
  State<ScanView> createState() => _ScanView();
}

class _ScanView extends State<ScanView> {
  bool read = false;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Barkodu çerçeveye getir')),
      body: MobileScanner(onDetect: (capture) {
        final code = capture.barcodes.firstOrNull?.rawValue;
        if (!read && code != null && RegExp(r'^[0-9-]{4,18}$').hasMatch(code)) {
          read = true;
          Navigator.pop(context, code);
        }
      }));
}

extension Cabinet on _Care {
  Future<Directory> folder(String key) async => Directory(
          '${(await getApplicationSupportDirectory()).path}/care/$uid/$key')
      .create(recursive: true);
  Future<void> attachments(RowData m) async {
    final dir = await folder("med-${m['id']}");
    if (!mounted) return;
    await sheet<void>(context, 'Kutu, reçete ve belgeler', (c, u) {
      final files = dir.listSync().whereType<File>().toList();
      Future<void> add(bool doc) async {
        try {
          String? path;
          if (doc) {
            path = (await FilePicker.platform.pickFiles(
                    type: FileType.custom,
                    allowedExtensions: ['pdf', 'jpg', 'png', 'jpeg']))
                ?.files
                .single
                .path;
          } else {
            path = (await ImagePicker()
                    .pickImage(source: ImageSource.camera, imageQuality: 84))
                ?.path;
          }
          if (path == null) return;
          final f = File(path);
          if (await f.length() > 15000000) throw Exception();
          final ext = doc ? path.split('.').last.toLowerCase() : 'jpg';
          if (!['jpg', 'jpeg', 'pdf', 'png'].contains(ext)) return;
          await f.copy(
              '${dir.path}/${doc ? "Belge" : "Kutu"}-${DateTime.now().millisecondsSinceEpoch}.$ext');
          if (c.mounted) u(() {});
        } catch (_) {
          if (c.mounted)
            await confirm(c, 'Ek alınamadı',
                'Kamera iznini, dosya türünü ve 15 MB sınırını kontrol et.',
                label: 'Tamam');
        }
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        note(
            'Ekler bu cihazın uygulama alanında tutulur. Bakım verenlerle paylaşılmaz.'),
        gap,
        Wrap(spacing: 8, children: [
          FilledButton.icon(
              onPressed: () => add(false),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Kutu çek')),
          OutlinedButton.icon(
              onPressed: () => add(true),
              icon: const Icon(Icons.attach_file),
              label: const Text('Belge seç'))
        ]),
        gap,
        for (final f in files)
          ListTile(
              contentPadding: EdgeInsets.zero,
              leading: f.path.endsWith('.pdf')
                  ? const Icon(Icons.picture_as_pdf)
                  : Image.file(f, width: 54, fit: BoxFit.cover),
              title: Text(f.path.split('/').last),
              onTap: () => Navigator.push(
                  c,
                  MaterialPageRoute(
                      builder: (_) => Scaffold(
                          appBar: AppBar(title: const Text('Belge')),
                          body: f.path.endsWith('.pdf')
                              ? PdfPreview(
                                  build: (_) => f.readAsBytes(),
                                  allowSharing: false,
                                  allowPrinting: false,
                                  canChangeOrientation: false,
                                  canChangePageFormat: false)
                              : Center(
                                  child: InteractiveViewer(
                                      child: Image.file(f)))))),
              trailing: IconButton(
                  onPressed: () async {
                    if (await confirm(
                        c, 'Eki sil?', 'Bu cihazdan kaldırılacak.')) {
                      await f.delete();
                      if (c.mounted) u(() {});
                    }
                  },
                  icon: const Icon(Icons.delete_outline)))
      ]);
    });
  }

  Future<void> medicine([RowData? existing]) async {
    final m = existing ?? {};
    final name = TextEditingController(text: m['name']),
        strength = TextEditingController(text: m['dosage']),
        count = TextEditingController(text: "${m['stockCount'] ?? 0}"),
        threshold = TextEditingController(text: "${m['stockThreshold'] ?? 5}"),
        bar = TextEditingController(text: m['barcode']),
        cat = TextEditingController(text: m['category'] ?? 'Genel');
    String form = m['form'] ?? 'Tablet', msg = '';
    bool saving = false, refill = m['refill'] ?? false;
    DateTime? expiry = DateTime.tryParse(m['expiryDate'] ?? '');
    final result = await sheet<int>(
        context, existing == null ? 'İlaç ekle · $person' : 'İlacı düzenle',
        (c, u) {
      Future<void> scan() async {
        final code = await Navigator.push<String>(
            c, MaterialPageRoute(builder: (_) => const ScanView()));
        if (code == null || !c.mounted) return;
        bar.text = code;
        try {
          final r = await api.get('/medications/barcode/$code');
          if (c.mounted &&
              await confirm(c, 'Bulunan ürünü kontrol et',
                  "${r.data['name']}\n${r.data['form']}\nKutu ile aynıysa adı aktar.",
                  label: 'Adı aktar')) name.text = r.data['name'];
        } catch (_) {
          if (c.mounted)
            u(() => msg = 'Barkod alındı. Eşleşme yok, ürün adını gir.');
        }
      }

      Future<void> save() async {
        final n = int.tryParse(count.text), k = int.tryParse(threshold.text);
        if (name.text.trim().isEmpty ||
            n == null ||
            k == null ||
            n < 0 ||
            k < 0) {
          u(() => msg = 'Ürün adını, stoğu ve eşiği kontrol et.');
          return;
        }
        if (saving) return;
        u(() => saving = true);
        try {
          final result = await api.post('/care/medicine', data: {
            'id': m['id'],
            'name': name.text.trim(),
            'form': form,
            'stockCount': n,
            'previousStock': m['stockCount'],
            'stockThreshold': k,
            'barcode': bar.text,
            'category': cat.text.trim().isEmpty ? 'Genel' : cat.text.trim(),
            'expiryDate': expiry == null ? null : day(expiry!),
            'refill': refill,
            'profile': profile,
            'dosage': strength.text
          });
          if (c.mounted) Navigator.pop(c, result.data['id'] as int);
        } catch (e) {
          if (c.mounted)
            u(() {
              saving = false;
              msg = problem(e);
            });
        }
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 6, children: [
          OutlinedButton.icon(
              onPressed: scan,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Barkod')),
          OutlinedButton.icon(
              onPressed: () async {
                final value = await recognize(c);
                if (value != null) name.text = value;
              },
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Kutuyu oku'))
        ]),
        gap,
        field(bar, 'Barkod'),
        field(name, 'İlaç adı'),
        field(strength, 'Kutu üzerindeki güç / açıklama'),
        field(cat, 'Kategori'),
        Wrap(spacing: 6, children: [
          for (final f in forms)
            ChoiceChip(
                label: Text(f),
                avatar: Icon(symbol(f), size: 18),
                selected: form == f,
                onSelected: (_) => u(() => form = f))
        ]),
        if (own?['ai'] == true)
          TextButton.icon(
              onPressed: () async {
                if (!await confirm(c, 'Forma bak',
                    'Yalnızca ürün adı Groq servisine gönderilecek. Kişisel bilgi ekleme.',
                    label: 'Gönder')) return;
                try {
                  final r = await api
                      .post('/medications/ai-info', data: {'name': name.text});
                  if (c.mounted)
                    u(() {
                      form = r.data['form'];
                      msg = 'Önerilen formu kutudan doğrula.';
                    });
                } catch (_) {
                  if (c.mounted)
                    u(() => msg = 'Form önerilemedi. Kutudan seç.');
                }
              },
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Ürün adından form öner')),
        gap,
        Row(children: [
          Expanded(child: field(count, 'Stok', number: true)),
          space(10),
          Expanded(child: field(threshold, 'Kritik eşik', number: true))
        ]),
        ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text(
                expiry == null ? 'Son kullanma tarihi seç' : dateText(expiry!)),
            onTap: () async {
              final value = await calendar(expiry ?? now);
              if (c.mounted && value != null) u(() => expiry = value);
            },
            trailing: expiry == null
                ? null
                : IconButton(
                    onPressed: () => u(() => expiry = null),
                    icon: const Icon(Icons.close))),
        note('30, 15 ve 7 gün önce hatırlatma planlanır.'),
        SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: refill,
            title: const Text('Temin listesine ekle'),
            onChanged: (v) => u(() => refill = v)),
        if (msg.isNotEmpty) Text(msg),
        gap,
        FilledButton(
            onPressed: saving ? null : save,
            child: Text(saving ? 'Kaydediliyor…' : 'Kaydet'))
      ]);
    });
    if (result == null || !mounted) return;
    await refresh();
    if (existing == null &&
        mounted &&
        meds.any((e) => e['id'] == result) &&
        await confirm(context, 'İlaç eklendi',
            'Bu ilaç için hatırlatıcı oluşturmak ister misin?',
            label: 'Plan oluştur')) await plan(result);
  }

  Future<void> plan([int? initial]) async {
    if (meds.isEmpty) {
      say('Önce bu profile ilaç ekle.');
      return;
    }
    final phrase = TextEditingController(),
        amount = TextEditingController(text: '1'),
        every = TextEditingController(text: '1');
    int id = initial ?? meds.first['id'], repeat = 10;
    DateTime start = focus.isBefore(midnight(now)) ? now : focus;
    var times = <String>{}, days = {1, 2, 3, 4, 5, 6, 7};
    String msg = '';
    bool saving = false;
    final saved = await sheet<bool>(context, 'Hatırlatıcı planı', (c, u) {
      Future<void> addTime() async {
        final time = await showTimePicker(
            context: c,
            initialTime: TimeOfDay.now(),
            builder: (c, w) => MediaQuery(
                data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
                child: w!));
        if (c.mounted && time != null)
          u(() => times.add('${two(time.hour)}:${two(time.minute)}'));
      }

      Future<void> submit() async {
        final step = int.tryParse(every.text) ?? 0,
            n = int.tryParse(amount.text) ?? 0;
        if (times.isEmpty ||
            days.isEmpty ||
            step < 1 ||
            step > 365 ||
            n < 1 ||
            n > 999) {
          u(() => msg = 'Saat, gün, aralık ve miktarı kontrol et.');
          return;
        }
        final m = meds.firstWhere((m) => m['id'] == id);
        if (!await confirm(c, 'Planı kontrol et',
                "$person • ${m['name']}\n${dateText(start)} itibarıyla ${step == 1 ? 'her gün' : '$step günde bir'}\n${(times.toList()..sort()).join(' · ')}\n${step == 1 ? days.map((d) => weekdays[d - 1]).join(', ') : ''}\nHer kayıt için $n stok birimi.\nReçetendeki bilgileri kontrol ettin mi?",
                label: 'Planı kaydet') ||
            !c.mounted ||
            saving) return;
        u(() => saving = true);
        try {
          await api.post('/care/plan', data: {
            'medicationId': id,
            'times': times.toList(),
            'startDay': day(start),
            'intervalDays': step,
            'daysOfWeek': step == 1 ? days.toList() : [1, 2, 3, 4, 5, 6, 7],
            'dosageAmount': n,
            'repeatAfter': repeat
          });
          if (c.mounted) Navigator.pop(c, true);
        } catch (e) {
          if (c.mounted)
            u(() {
              saving = false;
              msg = problem(e);
            });
        }
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<int>(
            initialValue: id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'İlaç'),
            items: [
              for (final m in meds)
                DropdownMenuItem<int>(value: m['id'], child: Text(m['name']))
            ],
            onChanged: (v) => u(() => id = v!)),
        gap,
        field(phrase, 'Türkçe plan yaz',
            hint: 'Her sabah 9’da ve akşam 8’de', lines: 2),
        OutlinedButton.icon(
            onPressed: () {
              final draft = parsePlan(phrase.text);
              u(() {
                if (draft.times.isEmpty) {
                  msg = 'Saat bulunamadı. Saatleri elle seç.';
                  return;
                }
                times = draft.times.toSet();
                days = draft.days.toSet();
                every.text = '${draft.interval}';
                msg = 'Taslak oluşturuldu. Saatleri ve günleri kontrol et.';
              });
            },
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Metinden taslak çıkar')),
        if (own?['ai'] == true)
          TextButton(
              onPressed: saving
                  ? null
                  : () async {
                      final raw = phrase.text.trim();
                      if (raw.isEmpty || raw.length > 240) {
                        u(() => msg =
                            'En fazla 240 karakterlik bir saat ifadesi yaz.');
                        return;
                      }
                      if (!await confirm(c, 'Groq ile saatleri çöz',
                              'Yalnızca aşağıdaki ifadeyi sunucuna ve Groq’a ileteceğiz. Ad, ilaç adı ve özel bilgi yazma. Sonuçları kontrol et.\n\n$raw',
                              label: 'Gönder') ||
                          !c.mounted) return;
                      u(() => saving = true);
                      try {
                        final result = await api.post('/assistant/times',
                            data: {'consent': true, 'text': raw});
                        if (!c.mounted) return;
                        final hours = List<String>.from(result.data['times']);
                        if (!await confirm(c, 'Saatleri karşılaştır',
                                "$raw\n\n${hours.join(' · ')}\n\nSaatler yanlış olabilir. Günleri ve tekrarı ayrıca kontrol et.",
                                label: 'Taslağa aktar') ||
                            !c.mounted) return;
                        final draft = parsePlan(raw);
                        u(() {
                          times = hours.toSet();
                          days = draft.days.toSet();
                          every.text = '${draft.interval}';
                          msg = 'Gün ve saatleri doğrula.';
                        });
                      } catch (_) {
                        if (c.mounted)
                          u(() => msg =
                              'Saatler çözülemedi. Elle saat ekleyebilirsin.');
                      } finally {
                        if (c.mounted) u(() => saving = false);
                      }
                    },
              child: const Text('Yazıyla belirtilen saatleri Groq ile çöz')),
        gap,
        bold('Saatler'),
        Wrap(spacing: 6, children: [
          for (final t in times.toList()..sort())
            InputChip(
                label: Text(t), onDeleted: () => u(() => times.remove(t))),
          ActionChip(label: const Text('+ Saat'), onPressed: addTime)
        ]),
        ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Başlangıç • ${dateText(start)}'),
            trailing: const Icon(Icons.calendar_month),
            onTap: () async {
              final d = await calendar(start);
              if (c.mounted && d != null)
                u(() => start = d.isBefore(midnight(now)) ? now : d);
            }),
        field(amount, 'Her seferinde düşülecek stok birimi', number: true),
        TextField(
            controller: every,
            keyboardType: TextInputType.number,
            onChanged: (_) => u(() {}),
            decoration: const InputDecoration(labelText: 'Kaç günde bir?')),
        if (every.text == '1')
          Wrap(spacing: 5, children: [
            for (int i = 1; i <= 7; i++)
              FilterChip(
                  label: Text(weekdays[i - 1]),
                  selected: days.contains(i),
                  onSelected: (v) => u(() {
                        if (v) {
                          days.add(i);
                        } else if (days.length > 1) {
                          days.remove(i);
                        }
                      }))
          ])
        else
          note('Seçilen başlangıçtan itibaren gün aralığı kullanılır.'),
        gap,
        bold('Yanıt gelmezse bir kez tekrarla'),
        Wrap(spacing: 6, children: [
          for (final n in [0, 5, 10, 15, 30])
            ChoiceChip(
                label: Text(n == 0 ? 'Kapalı' : '$n dk'),
                selected: repeat == n,
                onSelected: (_) => u(() => repeat = n))
        ]),
        if (msg.isNotEmpty) Text(msg),
        gap,
        FilledButton(
            onPressed: saving ? null : submit,
            child: const Text('Önizle ve onayla'))
      ]);
    });
    if (saved == true) {
      try {
        if (!await permissions())
          say('Bildirim izni kapalı. Sistem ayarlarını kontrol et.');
      } catch (_) {}
      await refresh();
    }
  }

  List<Widget> cabinet() {
    final filtered = meds
        .where((m) =>
            (!refills ||
                m['refill'] == true ||
                m['stockCount'] <= m['stockThreshold']) &&
            (category == 'Tümü' || m['category'] == category) &&
            m['name'].toString().toLowerCase().contains(query.toLowerCase()))
        .toList();
    return [
      section(
          'İlaç dolabım', link == 0 ? '+ İlaç ekle' : null, () => medicine()),
      TextFormField(
          initialValue: query,
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search), hintText: 'İlaç ara'),
          onChanged: (s) => edit(() => query = s)),
      gap,
      Wrap(spacing: 6, children: [
        FilterChip(
            label: const Text('Temin listesi'),
            selected: refills,
            onSelected: (v) => edit(() => refills = v)),
        if (link == 0)
          for (final cat in {
            'Tümü',
            ...meds.map((m) => m['category'] as String)
          })
            ChoiceChip(
                label: Text(cat),
                selected: cat == category,
                onSelected: (_) => edit(() => category = cat))
      ]),
      gap,
      if (filtered.isEmpty) panel(const Text('Bu görünümde ilaç yok.')),
      for (final m in filtered) medCard(m)
    ];
  }

  Widget medCard(RowData m) {
    final expiry = DateTime.tryParse(m['expiryDate'] ?? '');
    final empty = emptyDate(m, now);
    final low = m['stockCount'] <= m['stockThreshold'];
    final left = expiry == null ? null : distance(expiry, now);
    return panel(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        tile(context, symbol(m['form'])),
        space(12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          bold(m['name'], 19),
          note("${m['form']} • ${m['dosage']} ${m['category'] ?? ''}")
        ])),
        if (link == 0)
          IconButton(
              onPressed: () => medicine(m),
              icon: const Icon(Icons.edit_outlined))
      ]),
      gap,
      bold("${m['stockCount']} birim kaldı${low ? ' • Kritik' : ''}", 16,
          low ? colors.error : colors.primary),
      note(empty == null
          ? 'Bir yıl içinde tahmini bitiş yok veya plan eksik.'
          : 'Plana göre tahmini bitiş • ${dateText(empty)}'),
      if (expiry != null)
        Text(
            "SKT • ${dateText(expiry)}${left! < 0 ? ' · Süresi doldu' : left <= 30 ? ' · $left gün' : ''}",
            style:
                TextStyle(color: left <= 30 ? colors.error : colors.onSurface)),
      for (final r in rows(m['reminders']).where((v) => v['isActive'] == true))
        ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.alarm),
            title: Text(r['time']),
            subtitle: Text(r['intervalDays'] > 1
                ? "${r['intervalDays']} günde bir"
                : (r['daysOfWeek'] as List)
                    .map((i) => weekdays[(i as int) - 1])
                    .join(' ')),
            trailing: link != 0
                ? null
                : TextButton(
                    onPressed: () async {
                      if (await confirm(context, 'Saat durdurulsun mu?',
                          'Geçmiş kayıtlar korunur.'))
                        await run(() => api.post("/care/stop/${r['id']}"));
                    },
                    child: const Text('Durdur'))),
      if (link == 0)
        Wrap(spacing: 6, children: [
          TextButton.icon(
              onPressed: () => plan(m['id']),
              icon: const Icon(Icons.add_alarm),
              label: const Text('Plan')),
          TextButton.icon(
              onPressed: () => attachments(m),
              icon: const Icon(Icons.attach_file),
              label: const Text('Belgeler')),
          IconButton(
              tooltip: 'Sil',
              onPressed: () async {
                if (await confirm(context, 'İlacı sil?',
                    'İlaç, planlar, geçmiş ve cihazdaki ekler silinecek.',
                    label: 'Sil'))
                  await run(() async {
                    await api.delete("/medications/${m['id']}");
                    await (await folder("med-${m['id']}"))
                        .delete(recursive: true);
                  });
              },
              icon: Icon(Icons.delete_outline, color: colors.error))
        ])
    ]));
  }
}
