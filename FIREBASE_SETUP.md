# Configuração do Firebase — OMMC Gabaritos

Este projeto já está integrado com **Firebase Authentication** (e-mail e senha) e **Cloud Firestore** (persistência em tempo real de usuários, provas/gabaritos oficiais, lotes, fila de revisão e ranking/resultados).

## 1. Conectar seu projeto Firebase

No diretório raiz do projeto, execute:

```bash
firebase login
flutterfire configure
```

O comando `flutterfire configure` sobrescreverá `lib/firebase_options.dart` com as chaves reais do seu projeto Firebase (Android, iOS, macOS e Web).

## 2. Ativar serviços no Console do Firebase

1. **Authentication** → *Sign-in method* → Ative **E-mail/senha**.
2. **Cloud Firestore** → Crie o banco de dados em modo de produção.
3. Publique as regras de segurança incluídas em `firestore.rules`:

```bash
firebase deploy --only firestore:rules
```

## 3. Coleções do Cloud Firestore

Ao realizar o primeiro login em um banco vazio, o aplicativo cria automaticamente o conjunto inicial da OMMC 2026 nas seguintes coleções:

- `users/{uid}` — perfil do membro da comissão corretora
- `exams/{examId}` — metadados da prova e mapa do gabarito oficial (`officialAnswers`)
- `batches/{batchId}` — lotes de gabaritos enviados (`#LOT-048`, `#LOT-047`, etc.)
- `reviews/{reviewId}` — fila de revisão de rasuras e marcações em branco (YOLO26n)
- `student_results/{resultId}` — pontuação e comparativo questão a questão por estudante
