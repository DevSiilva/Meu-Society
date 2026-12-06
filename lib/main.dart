import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'telas/novo_agendamento.dart';
import 'firebase_options.dart';
import 'telas/agendamentos.dart';
import 'telas/gerenciar_horarios.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const MeuSocietyApp());
}

class MeuSocietyApp extends StatelessWidget {
  const MeuSocietyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Meu Society',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const VerificarLogin(),
    );
  }
}

class VerificarLogin extends StatelessWidget {
  const VerificarLogin({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.data != null) {
          return const TelaInicial();
        }

        return const TelaLogin();
      },
    );
  }
}

// TELA DE LOGIN

class TelaLogin extends StatefulWidget {
  const TelaLogin({super.key});

  @override
  State<TelaLogin> createState() => _TelaLoginState();
}

class _TelaLoginState extends State<TelaLogin> {
  final emailController = TextEditingController();
  final senhaController = TextEditingController();

  bool carregando = false;

  Future<void> entrar() async {
    setState(() {
      carregando = true;
    });

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: senhaController.text,
      );
    } on FirebaseAuthException catch (e) {
      String mensagem = 'Não foi possível entrar.';

      if (e.code == 'invalid-credential' ||
          e.code == 'wrong-password' ||
          e.code == 'user-not-found') {
        mensagem = 'E-mail ou senha incorretos.';
      } else if (e.code == 'invalid-email') {
        mensagem = 'Digite um e-mail válido.';
      } else if (e.code == 'network-request-failed') {
        mensagem = 'Verifique sua conexão com a internet.';
      }

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(mensagem)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro inesperado: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          carregando = false;
        });
      }
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    senhaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F4),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.sports_soccer, color: Colors.green, size: 80),
              const SizedBox(height: 12),
              const Text(
                'Meu Society',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text('Entre para gerenciar seu society.'),
              const SizedBox(height: 32),

              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mail',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 16),

              TextField(
                controller: senhaController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Senha',
                  prefixIcon: Icon(Icons.lock_outline),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: carregando ? null : entrar,
                  child: carregando
                      ? const CircularProgressIndicator()
                      : const Text('Entrar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// TELA INICIAL

class TelaInicial extends StatelessWidget {
  const TelaInicial({super.key});

  Future<void> testarFirebase(BuildContext context) async {
    try {
      await FirebaseFirestore.instance
          .collection('teste_conexao')
          .limit(1)
          .get();

      if (!context.mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Firestore funcionando!')));
    } on FirebaseException catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erro Firebase: ${e.code}')));
    }
  }

  Future<void> sair(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
  }

  // ABRIR NOVO AGENDAMENTO

  void abrirNovoAgendamento(BuildContext context) {
    debugPrint('CLIQUE DETECTADO: NOVO AGENDAMENTO');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Abrindo novo agendamento...'),
        duration: Duration(seconds: 1),
      ),
    );

    Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const NovoAgendamento()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F4),

      appBar: AppBar(
        title: const Text(
          'Meu Society',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Sair',
            icon: const Icon(Icons.logout),
            onPressed: () => sair(context),
          ),
        ],
      ),

      body: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Olá! Bem-vindo 👋',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            const Text(
              'Gerencie os horários do seu society.',
              style: TextStyle(fontSize: 16),
            ),

            const SizedBox(height: 28),

            // AGENDAMENTOS
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.calendar_month,
                  color: Colors.green,
                  size: 35,
                ),
                title: const Text('Agendamentos'),
                subtitle: const Text('Consulte os horários reservados.'),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => Agendamentos()));
                },
              ),
            ),

            // NOVO AGENDAMENTO
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                leading: const Icon(
                  Icons.add_circle_outline,
                  color: Colors.green,
                  size: 35,
                ),
                title: const Text(
                  'Novo agendamento',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text('Reserve um horário para um cliente.'),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  abrirNovoAgendamento(context);
                },
              ),
            ),

            // GERENCIAR HORÁRIOS
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.settings,
                  color: Colors.green,
                  size: 35,
                ),
                title: const Text('Gerenciar horários'),
                subtitle: const Text('Configure os horários disponíveis.'),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const GerenciarHorarios(),
                    ),
                  );
                },
              ),
            ),

            // TESTAR FIREBASE
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.cloud_outlined,
                  color: Colors.blue,
                  size: 35,
                ),
                title: const Text('Testar Firebase'),
                subtitle: const Text('Verificar acesso ao banco.'),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () => testarFirebase(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
