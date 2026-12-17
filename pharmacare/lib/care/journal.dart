part of 'care.dart';

String stateText(Dose d) => switch (d.state) {
      'taken' => lang('Alındı', 'Taken'),
      'skipped' => lang('Atlandı', 'Skipped'),
      'snoozed' => 'Ertelendi',
      _ => lang('Yanıtsız', 'Unanswered')
    };

extension Journal on _Care {
  Future<void> report(Stats s) async {
    try {
      final font =
          pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
      final pdf =
          pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));
      final filterLabel =
          meds.where((m) => m['id'] == reportMedicine).firstOrNull?['name'] ??
              lang('Tüm ilaçlar', 'All medicines');
      final title =
          '$person • $filterLabel • ${dateText(from)} – ${dateText(until)}';
      final records = s.events;
      pdf.addPage(pw.MultiPage(
          maxPages: 400,
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          header: (c) => pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 14),
              padding: const pw.EdgeInsets.all(13),
              width: double.infinity,
              color: PdfColors.teal900,
              child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('PharmaCare   /   İlaç takip raporu',
                        style:
                            pw.TextStyle(color: PdfColors.white, fontSize: 17)),
                    pw.SizedBox(height: 6),
                    pw.Text(title,
                        style:
                            pw.TextStyle(color: PdfColors.teal50, fontSize: 10))
                  ])),
          footer: (c) => pw.Text(
              'Kişisel kayıt • Klinik doğrulama içermez     ${c.pageNumber} / ${c.pagesCount}',
              style: const pw.TextStyle(fontSize: 9)),
          build: (c) => [
                pw.Text(s.summary),
                pw.SizedBox(height: 8),
                pw.Text(
                    'Uyum = alınan / zamanı gelen planlar. Yanıtsız kayıtlar kesin olarak atlandığı anlamına gelmez.',
                    style: const pw.TextStyle(fontSize: 9)),
                pw.SizedBox(height: 15),
                if (records.isNotEmpty)
                  pw.TableHelper.fromTextArray(
                      headerDecoration:
                          const pw.BoxDecoration(color: PdfColors.teal100),
                      headerStyle: pw.TextStyle(font: font, fontSize: 9),
                      cellStyle: pw.TextStyle(font: font, fontSize: 9),
                      oddRowDecoration:
                          const pw.BoxDecoration(color: PdfColors.grey100),
                      border: null,
                      headers: [
                        'Plan',
                        'İlaç ve form',
                        'Birim',
                        'Durum',
                        'Kayıt zamanı'
                      ],
                      data: [
                        for (final d in records)
                          [
                            '${day(d.at)}\n${clock(d.at)}',
                            "${d.med['name']}\n${d.med['form']} ${d.med['dosage']}",
                            "${d.log?['amount'] ?? d.r['dosageAmount']}",
                            stateText(d),
                            d.log == null
                                ? '—'
                                : DateTime.parse(d.log!['loggedAt'])
                                    .toLocal()
                                    .toString()
                                    .substring(0, 16)
                          ]
                      ])
              ]));
      final bytes = await pdf.save();
      if (!mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (c) => Scaffold(
                  appBar: AppBar(
                      title: Text(lang('Rapor önizleme', 'Report preview'))),
                  body: PdfPreview(
                      pdfFileName: 'PharmaCare-${day(until)}.pdf',
                      build: (_) => bytes,
                      canChangePageFormat: false,
                      canChangeOrientation: false,
                      allowSharing: true))));
    } catch (_) {
      say('PDF oluşturulamadı. Tarih aralığını kısaltmayı dene.');
    }
  }

  Future<void> range() async {
    final result = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: now,
        initialDateRange: DateTimeRange(start: from, end: until),
        helpText: lang('Rapor aralığı', 'Date range'),
        saveText: lang('Uygula', 'Apply'));
    if (result != null) {
      if (result.duration.inDays > 365) {
        say('Tek rapor en fazla 366 gün olabilir.');
        return;
      }
      edit(() {
        from = result.start;
        until = result.end;
      });
    }
  }

  List<Widget> journal() {
    final chosen =
        meds.any((m) => m['id'] == reportMedicine) ? reportMedicine : null;
    final selected =
        meds.where((m) => chosen == null || m['id'] == chosen).toList();
    final s = Stats(timeline(selected, from, until), now);
    final prev =
        Stats(timeline(selected, shift(from, -7), shift(from, -1)), now);
    final diff = s.events.isEmpty || prev.events.isEmpty
        ? null
        : (100 * (s.taken / s.events.length - prev.taken / prev.events.length))
            .round();
    final summary =
        '$person • ${chosen == null ? "Tüm ilaçlar" : displayName(selected.first["name"])}\n${s.summary}';
    final n = distance(until, from) + 1;
    final step = n > 31 ? (n / 12).ceil() : 1;
    final count = n == 1 ? 6 : (n / step).ceil();
    final buckets = List.generate(count, (_) => <Dose>[]);
    for (final d in s.events) {
      buckets[n == 1 ? d.at.hour ~/ 4 : distance(d.at, from) ~/ step].add(d);
    }
    final peak = buckets.fold<int>(1, (prev, l) => math.max(prev, l.length));
    final m0 = DateTime(until.year, until.month);
    final all =
        timeline(selected, m0, DateTime(until.year, until.month + 1, 0));
    final details = s.events.reversed.toList();
    return [
      section(lang('Takip raporu', 'Tracking report'),
          lang('Tarih seç', 'Choose dates'), range),
      DropdownButtonFormField<int>(
          key: ValueKey(chosen),
          isExpanded: true,
          initialValue: chosen ?? 0,
          decoration: InputDecoration(
              labelText: lang('İlaç filtresi', 'Medicine filter')),
          items: [
            DropdownMenuItem(
                value: 0, child: Text(lang('Tüm ilaçlar', 'All medicines'))),
            for (final m in meds)
              DropdownMenuItem<int>(
                  value: m['id'],
                  child: Text(displayName(m['name']),
                      overflow: TextOverflow.ellipsis))
          ],
          onChanged: (v) => edit(() => reportMedicine = v == 0 ? null : v)),
      gap,
      note('${dateText(from)} — ${dateText(until)}'),
      gap,
      Wrap(spacing: 6, children: [
        for (final p in {
          1: lang('Günlük', 'Daily'),
          7: lang('Haftalık', 'Weekly'),
          30: lang('Aylık', 'Monthly')
        }.entries)
          ChoiceChip(
              label: Text(p.value),
              selected: n == p.key,
              onSelected: (_) => edit(() {
                    until = midnight(now);
                    from = shift(now, 1 - p.key);
                  }))
      ]),
      gap,
      panel(
          _iris,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            note(lang('Alındı olarak kaydedilen dozların oranı',
                'Doses recorded as taken')),
            gap,
            Center(
                child: CustomPaint(
                    painter: _Segments(
                        s.taken, s.skipped, s.missed, colors.outlineVariant),
                    child: SizedBox.square(
                        dimension: 132,
                        child: Center(
                            child: FittedBox(
                                child: bold(s.rate, 30, colors.primary)))))),
            if (n == 7) ...[
              gap,
              Text(diff == null
                  ? lang('Önceki haftayla karşılaştırmak için kayıt eksik.',
                      'Not enough data to compare weeks.')
                  : 'Önceki hafta ${prev.rate}  •  ${diff > 0 ? "+" : ""}$diff puan')
            ],
            gap,
            Wrap(spacing: 16, runSpacing: 6, children: [
              const Icon(Icons.circle, size: 12, color: _jade),
              bold('${s.taken} ${lang('alındı', 'taken')}', 15, colors.primary),
              const Icon(Icons.circle, size: 12, color: _rose),
              bold('${s.skipped} ${lang('atlandı', 'skipped')}', 15,
                  colors.error),
              const Icon(Icons.circle, size: 12, color: _amber),
              bold('${s.missed} ${lang('yanıtsız', 'unanswered')}', 15,
                  colors.onSurfaceVariant)
            ]),
            gap,
            SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child:
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (int i = 0; i < count; i++)
                    Builder(builder: (c) {
                      final b = Stats(buckets[i], now);
                      final text = n == 1
                          ? '${two(i * 4)}h'
                          : step == 1
                              ? '${shift(from, i).day}'
                              : '${i * step + 1}+';
                      return Tooltip(
                          message:
                              '${dateText(shift(from, n == 1 ? 0 : i * step))} • ${b.summary}',
                          child: SizedBox(
                              width: 41,
                              child: Column(children: [
                                FittedBox(child: Text(b.rate)),
                                space(5),
                                Container(
                                    width: 19,
                                    height: 112,
                                    clipBehavior: Clip.antiAlias,
                                    decoration: BoxDecoration(
                                        color: colors.surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(7)),
                                    child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          for (final p in [
                                            (b.missed, _amber),
                                            (b.skipped, _rose),
                                            (b.taken, _jade)
                                          ])
                                            Container(
                                                height: 111 * p.$1 / peak,
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topCenter,
                                                    end: Alignment.bottomCenter,
                                                    colors: [
                                                      p.$2,
                                                      p.$2.withAlpha(170)
                                                    ],
                                                  ),
                                                ))
                                        ])),
                                space(4),
                                note(text)
                              ])));
                    })
                ])),
            gap,
            note(n == 1
                ? 'Dört saatlik dilimler'
                : step > 1
                    ? 'Her sütun $step günlük bir aralık gösterir.'
                    : lang('Her sütun bir günü gösterir.',
                        'Each bar represents a day.')),
            const Divider(height: 30),
            Text(summary),
            gap,
            note(lang(
                'Yanıt yoksa ilaç alınmamış sayılmaz. Uyum, kaydedilen alımların zamanı gelen planlara oranıdır.',
                'Missing responses do not mean a dose was skipped. The percentage uses doses recorded as taken out of all due doses.')),
            gap,
            Wrap(spacing: 8, children: [
              SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                      onPressed: () => report(s),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: Text(lang('PDF raporu indir / paylaş',
                          'Download / share PDF')))),
              IconButton(
                  tooltip: lang('Özeti dinle', 'Listen to summary'),
                  onPressed: () => speak(summary),
                  icon: const Icon(Icons.volume_up_outlined))
            ])
          ])),
      section('${months[until.month - 1]} ${until.year}'),
      panel(
          _iris,
          GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final w in weekdays)
                  Center(child: FittedBox(child: note(w))),
                for (int i = 1; i < m0.weekday; i++) const SizedBox(),
                for (int i = 1;
                    i <= DateTime(until.year, until.month + 1, 0).day;
                    i++)
                  Builder(builder: (c) {
                    final date = DateTime(m0.year, m0.month, i);
                    final daily =
                        Stats(all.where((d) => d.at.day == i).toList(), now);
                    final full = daily.taken == daily.events.length;
                    return InkWell(
                        onTap: () => edit(() {
                              focus = date;
                              index = 0;
                            }),
                        child: Container(
                            alignment: Alignment.center,
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                                color: daily.events.isEmpty
                                    ? null
                                    : (full
                                            ? _jade
                                            : daily.skipped > 0
                                                ? _rose
                                                : _amber)
                                        .withAlpha(82),
                                borderRadius: BorderRadius.circular(11)),
                            child: FittedBox(
                                child: Text('$i',
                                    style: TextStyle(
                                        color: colors.onSurface,
                                        fontWeight: FontWeight.bold)))));
                  })
              ])),
      note(lang(
          'Yeşil tümü alındı, pembe atlanan var, turuncu yanıtsız var. Dokunarak günün tüm planını aç.',
          'Green means all taken, pink includes skips and orange has missing responses. Tap for the full day.')),
      section(
          lang('Kayıtlar • ${details.length}', 'Records • ${details.length}')),
      if (details.isEmpty)
        panel(
            _iris,
            note(
                lang('Bu aralıkta kayıt yok.', 'No records for these dates.'))),
      for (final d in details.take(50))
        panel(
            _iris,
            ListTile(
                title: Text(d.med['name']),
                subtitle: Text('${dateText(d.at)} • ${clock(d.at)}'),
                trailing: Text(stateText(d))),
            padding: 0),
      if (details.length > 50)
        note('Son 50 kayıt gösteriliyor. PDF seçili aralığın tamamını içerir.')
    ];
  }
}

class _Segments extends CustomPainter {
  final int taken, skipped, missing;
  final Color inactive;
  _Segments(this.taken, this.skipped, this.missing, this.inactive);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(7);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..color = inactive;
    canvas.drawOval(rect, paint);
    final total = taken + skipped + missing;
    if (total == 0) return;
    var a = -math.pi / 2;
    for (final x in [(taken, _jade), (skipped, _rose), (missing, _amber)]) {
      final arc = 2 * math.pi * x.$1 / total;
      if (arc > 0) canvas.drawArc(rect, a, arc, false, paint..color = x.$2);
      a += arc;
    }
  }

  @override
  bool shouldRepaint(_Segments old) =>
      old.taken != taken ||
      old.skipped != skipped ||
      old.missing != missing ||
      old.inactive != inactive;
}
