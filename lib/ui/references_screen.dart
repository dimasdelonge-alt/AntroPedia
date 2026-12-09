import 'package:flutter/material.dart';

/// Halaman Catatan Klinis & Referensi Ilmiah AntroPedia (ala panel Referensi Nutritools).
class ReferencesScreen extends StatelessWidget {
  const ReferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionCard(
                context,
                title: '1. Status Gizi & Perhitungan Z-Score WHO',
                icon: Icons.calculate_outlined,
                color: cs.primary,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.indigo.shade100),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Z = [(X / M)^L - 1] / (L x S)   (dan Z = ln(X / M) / S bila L = 0)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'X = nilai pengukuran anak (BB, PB/TB, IMT, atau LK); L, M, S = nilai tabel WHO (2006 untuk 0–5 tahun; 2007 untuk 5–19 tahun).',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const _Bullet('Umur dihitung persis (hari / 30,4375) dengan interpolasi linier antar titik LMS WHO.'),
                  const _Bullet('Bayi prematur (<37 minggu) otomatis memakai usia koreksi sampai usia kronologis 24 bulan.'),
                  const _Bullet('Koreksi cara ukur WHO ±0,7 cm otomatis diterapkan jika anak <2 tahun diukur berdiri (+0,7 cm) atau >=2 tahun diukur berbaring (-0,7 cm).'),
                  const _Bullet('Untuk nilai ekstrem (|Z| > 3 SD) pada indikator berbasis berat (BB/U, BB/TB, IMT/U), diterapkan metode Restricted WHO Correction sesuai WHO Anthro / AnthroPlus.'),
                ],
              ),
              const SizedBox(height: 14),
              _sectionCard(
                context,
                title: '2. Ambang Klasifikasi Permenkes RI No. 2 Tahun 2020 & WHO',
                icon: Icons.table_chart_outlined,
                color: Colors.teal.shade700,
                children: [
                  _refTable(
                    headers: const ['Indeks', '< -3 SD', '-3 SD s.d < -2 SD', '-2 SD s.d +1 SD', '> +1 SD s.d +2 SD', '> +2 SD'],
                    rows: const [
                      ['BB/U (0–60 bln)', 'BB Sangat Kurang', 'BB Kurang', 'BB Normal', 'Risiko BB Lebih (>+1 SD)', 'Risiko BB Lebih'],
                      ['PB/U atau TB/U', 'Sangat Pendek', 'Pendek (Stunting)', 'Normal (-2 s.d +3 SD)', 'Normal', 'Tinggi (>+3 SD)'],
                      ['BB/PB atau BB/TB (0–60 bln)', 'Gizi Buruk', 'Gizi Kurang (Wasting)', 'Gizi Baik', 'Berisiko Gizi Lebih', 'Gizi Lebih (>+2), Obesitas (>+3)'],
                      ['IMT/U (5–18 thn)', 'Gizi Buruk', 'Gizi Kurang', 'Gizi Baik', 'Gizi Lebih', 'Obesitas'],
                    ],
                  ),
                  const SizedBox(height: 8),
                  const _Bullet('Untuk anak > 5 tahun, indikator BB/TB dan Berat Badan Ideal (BBI) menggunakan persentase Waterlow berbasis Height Age terhadap kurva median CDC 2000 (Obesitas >120%, Overweight 110–120%, Normal 90–110%, Gizi Kurang 70–90%, Gizi Buruk <70%).'),
                ],
              ),
              const SizedBox(height: 14),
              _sectionCard(
                context,
                title: '3. Tinggi Potensi Genetik (TPG), CDC 2–20 Thn, & Growth Velocity',
                icon: Icons.show_chart,
                color: Colors.indigo,
                children: [
                  const _Bullet('TPG Anak Laki-laki = ((TB Ibu + 13 cm) + TB Ayah) / 2  ± 8,5 cm.'),
                  const _Bullet('TPG Anak Perempuan = ((TB Ayah - 13 cm) + TB Ibu) / 2  ± 8,5 cm.'),
                  const _Bullet('Evaluasi TPG Real-Time memproyeksikan target & rentang genetik anak di kurva CDC 2000 (usia 2–20 tahun) sesuai usia anak saat ini, dilengkapi plot opsional Bone Age.'),
                  const _Bullet('Growth Velocity menghitung laju kenaikan berat (g/minggu) dan laju pertumbuhan tinggi (cm/tahun, minimal interval 7 hari) dari riwayat kunjungan serial.'),
                ],
              ),
              const SizedBox(height: 14),
              _sectionCard(
                context,
                title: '4. Daftar Pustaka & Keterangan Lisensi',
                icon: Icons.menu_book_outlined,
                color: Colors.blueGrey.shade700,
                children: const [
                  _Bullet('1. Kementerian Kesehatan RI. Peraturan Menteri Kesehatan RI Nomor 2 Tahun 2020 tentang Standar Antropometri Anak.'),
                  _Bullet('2. World Health Organization. WHO Child Growth Standards (0–5 Years). Geneva: WHO; 2006.'),
                  _Bullet('3. de Onis M, Onyango AW, Borghi E, et al. Development of a WHO growth reference for school-aged children and adolescents (5–19 Years). Bull WHO. 2007;85:660–667.'),
                  _Bullet('4. Kuczmarski RJ, Ogden CL, Guo SS, et al. 2000 CDC Growth Charts for the United States. Vital Health Stat 11. 2002;(246):1–190.'),
                  _Bullet('5. UKK Nutrisi dan Penyakit Metabolik IDAI. Asuhan Nutrisi Pediatrik (ANP). Jakarta: IDAI.'),
                  SizedBox(height: 6),
                  Text(
                    'Seluruh standar di atas (WHO, Kemenkes RI, CDC 2000, Waterlow/TPG) adalah rujukan ilmiah publik tanpa pembatasan lisensi komersial seperti instrumen psikometrik berlisensi.',
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Colors.black54),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _refTable({
    required List<String> headers,
    required List<List<String>> rows,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(Colors.teal.shade50),
        columnSpacing: 18,
        dataRowMinHeight: 38,
        dataRowMaxHeight: 54,
        columns: headers
            .map((h) => DataColumn(
                  label: Text(
                    h,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ))
            .toList(),
        rows: rows
            .map(
              (r) => DataRow(
                cells: r
                    .map((cell) => DataCell(
                          Text(cell, style: const TextStyle(fontSize: 12)),
                        ))
                    .toList(),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  final String text;
  const _Bullet(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  ', style: TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
