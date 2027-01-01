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
      appBar: AppBar(
          title:
              Text(lang('Barkodu çerçeveye getir', 'Place barcode in frame'))),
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
    await sheet<void>(context,
        lang('Kutu, reçete ve belgeler', 'Box, prescriptions and files'),
        (c, u) {
      final files = dir.listSync().whereType<File>().toList();
      for (final f in files.reversed) {
        if (f.path.split('/').last.startsWith('Kutu-') &&
            prefs.getString('pc.photo.$uid.${m["id"]}') == null) {
          prefs.setString('pc.photo.$uid.${m["id"]}', f.path);
          break;
        }
      }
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
          final savedFile = await f.copy(
              '${dir.path}/${doc ? "Belge" : "Kutu"}-${DateTime.now().millisecondsSinceEpoch}.$ext');
          if (!doc)
            await prefs.setString('pc.photo.$uid.${m["id"]}', savedFile.path);
          if (c.mounted) u(() {});
        } catch (_) {
          if (c.mounted)
            await confirm(c, 'Ek alınamadı',
                'Kamera iznini, dosya türünü ve 15 MB sınırını kontrol et.',
                label: lang('Tamam', 'OK'));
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
              label: Text(lang('Kutu çek', 'Photograph box'))),
          OutlinedButton.icon(
              onPressed: () => add(true),
              icon: const Icon(Icons.attach_file),
              label: Text(lang('Belge seç', 'Choose file')))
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
                      if (prefs.getString('pc.photo.$uid.${m["id"]}') == f.path)
                        await prefs.remove('pc.photo.$uid.${m["id"]}');
                      if (c.mounted) u(() {});
                    }
                  },
                  icon: const Icon(Icons.delete_outline)))
      ]);
    });
  }

  Future<void> medicine([RowData? existing, String? scanned]) async {
    final m = existing ?? {};
    final name = TextEditingController(text: scanned ?? m['name']),
        strength = TextEditingController(text: m['dosage']),
        count = TextEditingController(text: "${m['stockCount'] ?? 0}"),
        threshold = TextEditingController(text: "${m['stockThreshold'] ?? 5}"),
        bar = TextEditingController(text: m['barcode']),
        cat = TextEditingController(text: m['category'] ?? 'Genel');
    String form = m['form'] ?? 'Tablet', msg = '';
    var chosen = existing == null ? defaultUnit(form) : unit(m);
    bool saving = false, refill = m['refill'] ?? false;
    DateTime? expiry = DateTime.tryParse(m['expiryDate'] ?? '');
    final result = await sheet<int>(
        context,
        existing == null
            ? lang('İlaç ekle · $person', 'Add medicine · $person')
            : lang('İlacı düzenle', 'Edit medicine'), (c, u) {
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
          final key = result.data['id'] as int;
          await prefs.setString('pc.unit.$uid.$key', chosen);
          if (existing == null || n != m['stockCount'])
            await prefs.setInt('pc.capacity.$uid.$key', n);
          if (c.mounted) Navigator.pop(c, key);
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
              label: Text(lang('Barkod', 'Barcode'))),
          OutlinedButton.icon(
              onPressed: () async {
                final value = await recognize(c);
                if (value != null) name.text = value;
              },
              icon: const Icon(Icons.document_scanner_outlined),
              label: Text(lang('Kutuyu oku', 'Scan package')))
        ]),
        gap,
        field(bar, lang('Barkod', 'Barcode')),
        field(name, lang('İlaç adı', 'Medicine name')),
        field(
            strength,
            lang('Kutu üzerindeki güç / açıklama',
                'Strength / description on the box')),
        field(cat, lang('Kategori', 'Category')),
        Wrap(spacing: 6, children: [
          for (final f in forms)
            ChoiceChip(
                label: Text(f),
                avatar: Icon(symbol(f), size: 18),
                selected: form == f,
                onSelected: (_) => u(() {
                      form = f;
                      chosen = defaultUnit(f);
                    }))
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
                      chosen = defaultUnit(form);
                      msg = 'Önerilen formu kutudan doğrula.';
                    });
                } catch (_) {
                  if (c.mounted)
                    u(() => msg = 'Form önerilemedi. Kutudan seç.');
                }
              },
              icon: const Icon(Icons.text_fields_rounded),
              label: Text(
                  lang('Ürün adından form öner', 'Suggest form from name'))),
        gap,
        DropdownButtonFormField<String>(
            key: ValueKey(form),
            initialValue: chosen,
            decoration:
                InputDecoration(labelText: lang('Stok birimi', 'Stock unit')),
            items: [
              for (final v in stockUnits)
                DropdownMenuItem(value: v, child: Text(v))
            ],
            onChanged: (v) => u(() => chosen = v!)),
        note(
            'Birim etiketi bu cihazda tutulur. Mevcut miktarlar dönüştürülmez. Tam sayı gir.'),
        gap,
        Row(children: [
          Expanded(child: field(count, lang('Stok', 'Stock'), number: true)),
          space(10),
          Expanded(
              child: field(threshold, lang('Kritik eşik', 'Low stock limit'),
                  number: true))
        ]),
        ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text(expiry == null
                ? lang('Son kullanma tarihi seç', 'Choose expiry date')
                : dateText(expiry!)),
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
            child: Text(saving
                ? lang('Kaydediliyor…', 'Saving…')
                : lang('Kaydet', 'Save')))
      ]);
    });
    if (result == null || !mounted) return;
    await refresh();
    if (existing == null &&
        mounted &&
        meds.any((e) => e['id'] == result) &&
        await confirm(context, 'İlaç eklendi',
            'Bu ilaç için hatırlatıcı oluşturmak ister misin?',
            label: lang('Plan oluştur', 'Create plan'))) await plan(result);
  }

  String get alarmHint => Platform.isIOS
      ? lang('Sessiz modda da çalabilir. Alarmı durdurmak doz kaydetmez.',
          'May sound in Silent Mode. Stopping does not log a dose.')
      : lang(
          'Android alarm sesi en fazla 60 saniye tekrarlanır. Durdurmak için bildirimi kaydır.',
          'Alarm sound repeats for up to 60 seconds. Swipe to dismiss.');

  Future<String?> alarmPermission() async {
    if (prefs.getBool('all_notifications_enabled') == false) {
      return lang('Önce Profil → Bildirimler ve alarmlar seçeneğini aç.',
          'Enable notifications and alarms in Profile first.');
    }
    final result = await requestDoseAlarms(alerts);
    if (result == 'ok') return null;
    if (result == 'unsupported')
      return lang(
          'Sistem alarmı için iOS 26 veya üzeri gerekir. Normal bildirim kullanabilirsin.',
          'System alarms require iOS 26 or later. Regular reminders are available.');
    return Platform.isIOS
        ? lang('Ayarlar → PharmaCare bölümünden alarm iznini kontrol et.',
            'Check alarm permissions in Settings → PharmaCare.')
        : lang('Bildirim ve kesin alarm izinlerini kontrol et.',
            'Check notification and exact alarm permissions.');
  }

  Future<void> changeAlarm(BuildContext detail, int rid, bool enabled) async {
    if (enabled) {
      final issue = await alarmPermission();
      if (issue != null) {
        if (detail.mounted) Navigator.pop(detail);
        say(issue);
        return;
      }
    }
    if (!detail.mounted || !mounted || link != 0) return;
    Navigator.pop(detail);
    try {
      if (!await prefs.setBool(alarmKey(uid, rid), enabled))
        throw StateError('storage');
      edit(() {});
      await syncAlerts(uid, rows(own?['meds']), people);
      final status = alarmNotice.value;
      say(status ??
          (enabled
              ? lang('Alarm seçildi. Yaklaşan saatleri kontrol et.',
                  'Alarm selected. Check upcoming times.')
              : lang('Alarm kapatıldı. Normal bildirim devam eder.',
                  'Alarm off. Regular reminders continue.')));
    } catch (_) {
      say(lang('Alarm güncellemesi doğrulanamadı. Planı yenile.',
          'Could not verify alarms. Refresh your plan.'));
    }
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
    bool saving = false, ring = false, checking = false;
    String? alarmIssue;
    final saved = await sheet<bool>(
        context, lang('Hatırlatıcı planı', 'Reminder plan'), (c, u) {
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
        if (checking || saving) return;
        final m = meds.firstWhere((m) => m['id'] == id);
        if (!await confirm(c, lang('Planı kontrol et', 'Check your plan'),
                "$person • ${m['name']}\n${dateText(start)} itibarıyla ${step == 1 ? 'her gün' : '$step günde bir'}\n${(times.toList()..sort()).join(' · ')}\n${step == 1 ? days.map((d) => weekdays[d - 1]).join(', ') : ''}\nHer kayıt için $n ${unit(m)}.\n${ring ? 'Bildirim + alarm' : 'Normal bildirim'}\nReçetendeki bilgileri kontrol ettin mi?",
                label: lang('Planı kaydet', 'Save plan')) ||
            !c.mounted ||
            saving) return;
        u(() => saving = true);
        try {
          final response = await api.post('/care/plan', data: {
            'medicationId': id,
            'times': times.toList(),
            'startDay': day(start),
            'intervalDays': step,
            'daysOfWeek': step == 1 ? days.toList() : [1, 2, 3, 4, 5, 6, 7],
            'dosageAmount': n,
            'repeatAfter': repeat
          });
          if (ring) {
            try {
              final ids = (response.data['reminderIds'] as List).cast<int>();
              if (ids.length != times.length) throw StateError('ids');
              for (final rid in ids) {
                if (!await prefs.setBool(alarmKey(uid, rid), true))
                  throw StateError('storage');
              }
            } catch (_) {
              alarmIssue =
                  'Plan kaydedildi. Alarmı Dolap bölümünden kontrol et.';
            }
          }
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
            decoration: InputDecoration(labelText: lang('İlaç', 'Medicine')),
            items: [
              for (final m in meds)
                DropdownMenuItem<int>(value: m['id'], child: Text(m['name']))
            ],
            onChanged: (v) => u(() => id = v!)),
        gap,
        field(phrase, lang('Türkçe plan yaz', 'Write a schedule in Turkish'),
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
            icon: const Icon(Icons.text_fields_rounded),
            label: Text(lang('Metinden taslak çıkar', 'Draft from text'))),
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
              child: Text(lang('Yazıyla belirtilen saatleri Groq ile çöz',
                  'Parse written times with Groq'))),
        gap,
        bold(lang('Saatler', 'Times')),
        Wrap(spacing: 6, children: [
          for (final t in times.toList()..sort())
            InputChip(
                label: Text(t), onDeleted: () => u(() => times.remove(t))),
          ActionChip(label: Text(lang('+ Saat', '+ Time')), onPressed: addTime)
        ]),
        ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(lang('Başlangıç • ${dateText(start)}',
                'Starts • ${dateText(start)}')),
            trailing: const Icon(Icons.calendar_month),
            onTap: () async {
              final d = await calendar(start);
              if (c.mounted && d != null)
                u(() => start = d.isBefore(midnight(now)) ? now : d);
            }),
        field(
            amount,
            lang(
                'Her seferinde düşülecek stok birimi', 'Stock units per entry'),
            number: true),
        TextField(
            controller: every,
            keyboardType: TextInputType.number,
            onChanged: (_) => u(() {}),
            decoration: InputDecoration(
                labelText: lang('Kaç günde bir?', 'Interval in days'))),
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
        if (Platform.isIOS || Platform.isAndroid) ...[
          panel(
              ring ? _indigo : _sky,
              SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                      ring ? Icons.alarm_on_rounded : Icons.alarm_add_rounded),
                  title: Text(lang('Alarm da kur', 'Add an alarm')),
                  subtitle: note(checking
                      ? lang('İzin kontrol ediliyor…', 'Checking permission…')
                      : alarmHint),
                  value: ring,
                  onChanged: saving || checking
                      ? null
                      : (v) async {
                          u(() {
                            checking = true;
                            msg = '';
                          });
                          final issue = v ? await alarmPermission() : null;
                          if (c.mounted)
                            u(() {
                              checking = false;
                              ring = v && issue == null;
                              msg = issue ?? '';
                            });
                        }),
              padding: 12),
          gap,
        ],
        bold(lang(
            'Yanıt gelmezse bir kez tekrarla', 'Repeat once if unanswered')),
        Wrap(spacing: 6, children: [
          for (final n in [0, 5, 10, 15, 30])
            ChoiceChip(
                label: Text(n == 0 ? lang('Kapalı', 'Off') : '$n dk'),
                selected: repeat == n,
                onSelected: (_) => u(() => repeat = n))
        ]),
        if (msg.isNotEmpty) Text(msg),
        gap,
        FilledButton(
            onPressed: saving || checking ? null : submit,
            child: Text(lang('Önizle ve onayla', 'Preview and confirm')))
      ]);
    });
    if (saved == true) {
      try {
        if (!await permissions())
          say('Bildirim izni kapalı. Sistem ayarlarını kontrol et.');
      } catch (_) {}
      await refresh();
      if (ring && mounted) {
        final info = alarmIssue ??
            (offline || error != null
                ? 'Planı yenileyip alarmı doğrula.'
                : alarmNotice.value);
        if (info != null) say(info);
      }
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
          lang('İlaç dolabım', 'Medicine cabinet'),
          link == 0 ? lang('+ İlaç ekle', '+ Add medicine') : null,
          () => medicine()),
      TextFormField(
          initialValue: query,
          decoration: InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: lang('İlaç ara', 'Search medicines')),
          onChanged: (s) => edit(() => query = s)),
      gap,
      Wrap(spacing: 6, children: [
        FilterChip(
            label: Text(lang('Temin listesi', 'Refill list')),
            selected: refills,
            onSelected: (v) => edit(() => refills = v)),
        if (link == 0)
          for (final cat in {
            'Tümü',
            ...meds.map((m) => m['category'] as String)
          })
            ChoiceChip(
                label: Text(cat == 'Tümü' ? lang('Tümü', 'All') : cat),
                selected: cat == category,
                onSelected: (_) => edit(() => category = cat))
      ]),
      gap,
      if (filtered.isEmpty)
        panel(_sky,
            Text(lang('Bu görünümde ilaç yok.', 'No medicines in this view.'))),
      for (final m in filtered) compact(m)
    ];
  }

  Widget medCard(RowData m, BuildContext detail) {
    final expiry = DateTime.tryParse(m['expiryDate'] ?? '');
    final empty = emptyDate(m, now);
    final low = m['stockCount'] <= m['stockThreshold'];
    final left = expiry == null ? null : distance(expiry, now);
    return panel(
        low ? _amber : _formTint(m['form']),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            photo(m),
            space(10),
            Expanded(
                child: note(
                    "${m['form']} • ${m['dosage']} • ${m['category'] ?? ''}")),
          ]),
          gap,
          bold("${m['stockCount']} ${unit(m)} kaldı${low ? ' • Kritik' : ''}",
              16, low ? colors.error : colors.primary),
          note(empty == null
              ? 'Bir yıl içinde tahmini bitiş yok veya plan eksik.'
              : 'Plana göre tahmini bitiş • ${dateText(empty)}'),
          if (expiry != null)
            Text(
                "SKT • ${dateText(expiry)}${left! < 0 ? ' · Süresi doldu' : left <= 30 ? ' · $left gün' : ''}",
                style: TextStyle(
                    color: left <= 30 ? colors.error : colors.onSurface)),
          if (m['barcode']?.toString().isNotEmpty == true)
            note("Barkod • ${m['barcode']}"),
          for (final r
              in rows(m['reminders']).where((v) => v['isActive'] == true)) ...[
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.alarm),
                title: Text(r['time']),
                subtitle: Text(r['intervalDays'] > 1
                    ? "${r['intervalDays']} günde bir"
                    : (r['daysOfWeek'] as List).toSet().length == 7
                        ? lang('Her gün', 'Every day')
                        : (r['daysOfWeek'] as List)
                            .map((i) => weekdays[(i as int) - 1])
                            .join(' ')),
                trailing: link != 0
                    ? null
                    : TextButton(
                        onPressed: () async {
                          Navigator.pop(detail);
                          if (await confirm(context, 'Saat durdurulsun mu?',
                              'Geçmiş kayıtlar korunur.'))
                            await run(() => api.post("/care/stop/${r['id']}"));
                        },
                        child: Text(lang('Durdur', 'Stop')))),
            if (link == 0 && (Platform.isIOS || Platform.isAndroid))
              SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text("${r['time']} · ${lang('Alarm', 'Alarm')}"),
                  subtitle: note(alarmHint),
                  value: prefs.getBool(alarmKey(uid, r['id'])) ?? false,
                  onChanged: (v) => changeAlarm(detail, r['id'], v)),
          ],
          if (link == 0)
            Wrap(spacing: 6, children: [
              TextButton.icon(
                  onPressed: () {
                    Navigator.pop(detail);
                    plan(m['id']);
                  },
                  icon: const Icon(Icons.add_alarm),
                  label: const Text('Plan')),
              TextButton.icon(
                  onPressed: () {
                    Navigator.pop(detail);
                    attachments(m).then((_) => edit(() {}));
                  },
                  icon: const Icon(Icons.attach_file),
                  label: Text(lang('Belgeler', 'Documents'))),
            ])
        ]));
  }
}
