import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/antro_repository.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _userController = TextEditingController();
  final _passController = TextEditingController();
  final _instController = TextEditingController();

  bool _isRegisterMode = false;
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    _instController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = context.read<AntroRepository>();
    final u = _userController.text.trim();
    final p = _passController.text.trim();

    if (u.isEmpty || p.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Username dan kata sandi wajib diisi.';
      });
      return;
    }

    if (_isRegisterMode) {
      await repo.registerAndLogin(
        username: u,
        password: p,
        institutionName: _instController.text,
      );
      if (mounted) setState(() => _loading = false);
      return;
    }

    final ok = await repo.login(u, p);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!ok) {
        _error = 'Username atau kata sandi tidak cocok. Coba akun demo "rskota".';
      }
    });
  }

  void _fillDemoAccount() {
    setState(() {
      _isRegisterMode = false;
      _userController.text = 'rskota';
      _passController.text = 'antropedia2026';
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              elevation: 2,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: cs.primary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.monitor_weight_outlined,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'AntroPedia',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: cs.primary,
                                letterSpacing: -0.3,
                              ),
                            ),
                            Text(
                              'Status Gizi, Kurva & Ekspor Excel Anak',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text(
                      _isRegisterMode
                          ? 'Daftar Akun Uji Coba Instansi'
                          : 'Masuk ke Akun Instansi / Dokter',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_isRegisterMode) ...[
                      TextField(
                        controller: _instController,
                        decoration: const InputDecoration(
                          labelText: 'Nama RS / Klinik / Puskesmas',
                          hintText: 'mis. RSUD Kota',
                          prefixIcon: Icon(Icons.local_hospital_outlined),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _userController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        hintText: 'mis. rskota',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passController,
                      obscureText: _obscure,
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Kata Sandi',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Text(
                          _error!,
                          style: TextStyle(fontSize: 12.5, color: Colors.red.shade800),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _isRegisterMode ? 'Buat Akun & Masuk' : 'Masuk',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          onPressed: _fillDemoAccount,
                          icon: const Icon(Icons.bolt, size: 16),
                          label: const Text('Isi Demo RS Kota'),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            _isRegisterMode = !_isRegisterMode;
                            _error = null;
                          }),
                          child: Text(
                            _isRegisterMode ? 'Sudah punya akun? Masuk' : 'Buat akun baru',
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Demo Instansi RS Kota → username: rskota | sandi: antropedia2026\n'
                        'Rujukan resmi: WHO Growth Standards 2006/2007, Permenkes 2/2020, CDC 2000 & TPG (bebas lisensi berbayar).',
                        style: TextStyle(fontSize: 11.5, color: Colors.teal.shade900),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
