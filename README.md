# Notre jeu Roblox

## Installation (une seule fois)

1. Accepte l'invitation GitHub reçue par mail, et installe [Roblox Studio](https://create.roblox.com/) si ce n'est pas fait.
2. Ouvre **PowerShell** dans le dossier où tu veux le projet, colle cette ligne et appuie sur Entrée :

```powershell
winget install --id Git.Git -e; $env:Path += ";C:\Program Files\Git\cmd"; git clone https://github.com/JockoBesne/roblox-game.git; cd roblox-game; powershell -ExecutionPolicy Bypass -File setup.ps1
```

Une page GitHub s'ouvrira pour te connecter, et on te demandera ton prénom et ton email.

3. Dans Claude (application ou claude.ai), va dans la section **Plugins**, cherche **roblox-dev** et installe-le.
   Il apprend à Claude les bonnes pratiques Roblox (sécurité, sauvegardes, tests).
4. Dans Roblox Studio : **Assistant › … › Manage MCP Servers › Enable Studio as MCP server**. Au premier lancement
   de `claude` dans le dossier, accepte le serveur **Roblox_Studio** : Claude pourra alors tester le jeu dans ton Studio.

## Tous les jours

Dans le dossier du projet, deux terminaux PowerShell :

```powershell
rojo serve
```

puis dans Roblox Studio : **Plugins > Rojo > Connect**. Dans le second terminal :

```powershell
claude
```

et dis à Claude ce que tu veux ajouter au jeu. Il crée une branche et une **Pull Request** ; Paul la relit et la
fusionne. Tu ne peux rien casser sur `main` : les pushs directs y sont bloqués.
