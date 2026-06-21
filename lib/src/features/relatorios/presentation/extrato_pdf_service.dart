import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../domain/extrato_cliente_data.dart';

/// Gera o "Extrato do Cliente" em PDF (dívidas em aberto + histórico de
/// recebimentos), pronto para compartilhar pelo WhatsApp.
class ExtratoPdfService {
  static final _moeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
  static final _data = DateFormat('dd/MM/yyyy');
  static final _dataHora = DateFormat('dd/MM/yyyy HH:mm');

  static final _green = PdfColor.fromHex('#10B981');
  static final _greenLight = PdfColor.fromHex('#D1FAE5');
  static final _red = PdfColor.fromHex('#EF4444');
  static final _redLight = PdfColor.fromHex('#FEE2E2');
  static final _slate = PdfColor.fromHex('#64748B');
  static final _dark = PdfColor.fromHex('#0F172A');
  static final _headerBg = PdfColor.fromHex('#1E293B');
  static final _rowAlt = PdfColor.fromHex('#F8FAFC');
  static final _border = PdfColor.fromHex('#E2E8F0');

  static Future<Uint8List> gerar(ExtratoClienteData d) async {
    final font = await PdfGoogleFonts.notoSansRegular();
    final fontBold = await PdfGoogleFonts.notoSansBold();

    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: fontBold),
        margin: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 28),
        header: (ctx) => _header(d, fontBold),
        footer: (ctx) => _footer(ctx, font),
        build: (ctx) => [
          pw.SizedBox(height: 12),
          _clienteBox(d, font, fontBold),
          pw.SizedBox(height: 16),
          _resumo(d, font, fontBold),
          pw.SizedBox(height: 20),
          if (d.fiados.isNotEmpty) ...[
            _sectionTitle('FIADOS EM ABERTO', fontBold),
            pw.SizedBox(height: 6),
            _tabelaFiados(d, font, fontBold),
            pw.SizedBox(height: 18),
          ],
          if (d.emprestimos.isNotEmpty) ...[
            _sectionTitle('EMPRÉSTIMOS EM ABERTO', fontBold),
            pw.SizedBox(height: 6),
            _tabelaEmprestimos(d, font, fontBold),
            pw.SizedBox(height: 18),
          ],
          if (d.recebimentos.isNotEmpty) ...[
            _sectionTitle('HISTÓRICO DE RECEBIMENTOS', fontBold),
            pw.SizedBox(height: 6),
            _tabelaRecebimentos(d, font, fontBold),
          ],
          if (d.semDividas && d.recebimentos.isEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.all(24),
              child: pw.Center(
                child: pw.Text('Cliente sem movimentações registradas.',
                    style: pw.TextStyle(font: font, color: _slate)),
              ),
            ),
        ],
      ),
    );
    return pdf.save();
  }

  static Future<void> compartilhar(ExtratoClienteData d) async {
    final bytes = await gerar(d);
    final nome =
        'extrato_${_slug(d.clienteNome)}_${DateFormat('yyyyMMdd').format(d.geradoEm)}.pdf';
    await Printing.sharePdf(bytes: bytes, filename: nome);
  }

  static Future<void> imprimir(ExtratoClienteData d) async {
    await Printing.layoutPdf(
      onLayout: (_) async => gerar(d),
      name: 'Extrato — ${d.clienteNome}',
    );
  }

  static String _slug(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');

  // ── Header ────────────────────────────────────────────────────────────────
  static pw.Widget _header(ExtratoClienteData d, pw.Font fontBold) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _border, width: 1)),
      ),
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(d.nomeLoja,
                  style: pw.TextStyle(font: fontBold, fontSize: 15, color: _dark)),
              pw.SizedBox(height: 2),
              pw.Text('Extrato do Cliente',
                  style: pw.TextStyle(fontSize: 10, color: _slate)),
            ],
          ),
          pw.Text('Gerado em ${_dataHora.format(d.geradoEm)}',
              style: pw.TextStyle(fontSize: 9, color: _slate)),
        ],
      ),
    );
  }

  static pw.Widget _footer(pw.Context ctx, pw.Font font) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.5)),
      ),
      padding: const pw.EdgeInsets.only(top: 6),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('Caderninho Digital',
              style: pw.TextStyle(font: font, fontSize: 8, color: _slate)),
          pw.Text('Página ${ctx.pageNumber} de ${ctx.pagesCount}',
              style: pw.TextStyle(font: font, fontSize: 8, color: _slate)),
        ],
      ),
    );
  }

  static pw.Widget _clienteBox(
      ExtratoClienteData d, pw.Font font, pw.Font fontBold) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _border, width: 0.5),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      padding: const pw.EdgeInsets.all(12),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(d.clienteNome,
                  style:
                      pw.TextStyle(font: fontBold, fontSize: 13, color: _dark)),
              pw.SizedBox(height: 2),
              pw.Text(d.clienteTelefone,
                  style: pw.TextStyle(font: font, fontSize: 10, color: _slate)),
            ],
          ),
          if (d.saldoCredito > 0)
            pw.Text('Saldo positivo: ${_moeda.format(d.saldoCredito)}',
                style: pw.TextStyle(font: fontBold, fontSize: 10, color: _green)),
        ],
      ),
    );
  }

  static pw.Widget _resumo(
      ExtratoClienteData d, pw.Font font, pw.Font fontBold) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: _greenLight,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
        border: pw.Border.all(color: _green, width: 0.5),
      ),
      padding: const pw.EdgeInsets.all(14),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        children: [
          _resumoItem('Fiados', _moeda.format(d.totalFiados), font, fontBold),
          _sep(),
          _resumoItem(
              'Empréstimos', _moeda.format(d.totalEmprestimos), font, fontBold),
          _sep(),
          _resumoItem('TOTAL A RECEBER', _moeda.format(d.totalGeral), font,
              fontBold,
              destaque: true),
        ],
      ),
    );
  }

  static pw.Widget _resumoItem(
    String label,
    String valor,
    pw.Font font,
    pw.Font fontBold, {
    bool destaque = false,
  }) {
    return pw.Column(
      children: [
        pw.Text(label, style: pw.TextStyle(font: font, fontSize: 8, color: _slate)),
        pw.SizedBox(height: 4),
        pw.Text(valor,
            style: pw.TextStyle(
                font: fontBold,
                fontSize: destaque ? 13 : 11,
                color: destaque ? _green : _dark)),
      ],
    );
  }

  static pw.Widget _sep() => pw.Container(height: 32, width: 0.5, color: _green);

  static pw.Widget _sectionTitle(String titulo, pw.Font fontBold) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: _headerBg,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: pw.Text(titulo,
          style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.white)),
    );
  }

  static pw.Widget _tabelaFiados(
      ExtratoClienteData d, pw.Font font, pw.Font fontBold) {
    final hoje = DateTime.now();
    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.5),
      children: [
        _headerRow(['Descrição', 'Valor', 'Saldo', 'Vencimento'],
            [0.40, 0.20, 0.20, 0.20], fontBold),
        ...d.fiados.asMap().entries.map((e) {
          final v = e.value;
          final venc = DateTime(v.dataVencimento.year, v.dataVencimento.month,
              v.dataVencimento.day);
          final vencido = v.saldoDevedor > 0 &&
              venc.isBefore(DateTime(hoje.year, hoje.month, hoje.day));
          final bg = vencido ? _redLight : (e.key.isOdd ? _rowAlt : PdfColors.white);
          return _row([
            v.descricao,
            _moeda.format(v.valorTotal),
            _moeda.format(v.saldoDevedor),
            _data.format(v.dataVencimento),
          ], [
            0.40,
            0.20,
            0.20,
            0.20
          ], font, fontBold, bg: bg, textColor: vencido ? _red : _dark, bold: vencido);
        }),
      ],
    );
  }

  static pw.Widget _tabelaEmprestimos(
      ExtratoClienteData d, pw.Font font, pw.Font fontBold) {
    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.5),
      children: [
        _headerRow(['Descrição', 'Principal', 'Juros', 'Total', 'Vencimento'],
            [0.32, 0.18, 0.16, 0.18, 0.16], fontBold),
        ...d.emprestimos.asMap().entries.map((e) {
          final emp = e.value;
          final vencido = emp.estaVencido;
          final bg = vencido ? _redLight : (e.key.isOdd ? _rowAlt : PdfColors.white);
          return _row([
            emp.descricao,
            _moeda.format(emp.valorPrincipalAtual),
            _moeda.format(emp.jurosCicloAtual),
            _moeda.format(emp.totalAReceber),
            _data.format(emp.dataVencimento),
          ], [
            0.32,
            0.18,
            0.16,
            0.18,
            0.16
          ], font, fontBold, bg: bg, textColor: vencido ? _red : _dark, bold: vencido);
        }),
      ],
    );
  }

  static pw.Widget _tabelaRecebimentos(
      ExtratoClienteData d, pw.Font font, pw.Font fontBold) {
    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.5),
      children: [
        _headerRow(['Data', 'Descrição', 'Valor recebido'],
            [0.24, 0.48, 0.28], fontBold),
        ...d.recebimentos.asMap().entries.map((e) {
          final m = e.value;
          final bg = e.key.isOdd ? _rowAlt : PdfColors.white;
          return _row([
            _data.format(m.data),
            m.titulo,
            _moeda.format(m.valorEntrou),
          ], [
            0.24,
            0.48,
            0.28
          ], font, fontBold, bg: bg, textColor: _dark, bold: false);
        }),
      ],
    );
  }

  static pw.TableRow _headerRow(
      List<String> headers, List<double> widths, pw.Font fontBold) {
    return pw.TableRow(
      decoration: pw.BoxDecoration(color: _headerBg),
      children: headers
          .map((h) => pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: pw.Text(h,
                    style: pw.TextStyle(
                        font: fontBold, fontSize: 8, color: PdfColors.white)),
              ))
          .toList(),
    );
  }

  static pw.TableRow _row(
    List<String> cells,
    List<double> widths,
    pw.Font font,
    pw.Font fontBold, {
    required PdfColor bg,
    required PdfColor textColor,
    required bool bold,
  }) {
    return pw.TableRow(
      decoration: pw.BoxDecoration(color: bg),
      children: cells
          .map((c) => pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: pw.Text(c,
                    style: pw.TextStyle(
                        font: bold ? fontBold : font,
                        fontSize: 8,
                        color: textColor)),
              ))
          .toList(),
    );
  }
}
