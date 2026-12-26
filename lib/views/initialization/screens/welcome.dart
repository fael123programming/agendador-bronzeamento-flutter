import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/settings/screens/default_values/default_values.dart';
import 'package:flutter/material.dart';

class Welcome extends StatelessWidget {
  const Welcome({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: BrandLogo(size: 132, radius: 28)),
                const SizedBox(height: 24),
                const SunPanel(
                  label: 'BOAS-VINDAS',
                  title: 'Fabi Bronze',
                  subtitle: 'Seu estúdio em um só lugar.',
                ),
                const SizedBox(height: 32),
                Text(
                  'Cada maca no seu tempo',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(
                  'Acompanhe as viradas, receba alertas e guarde o histórico de cada cliente.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: () =>
                      openPage(context, const DefaultValues(first: true)),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Configurar meu estúdio'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
