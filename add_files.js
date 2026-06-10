const xcode = require('xcode');
const fs = require('fs');

const projectPath = 'BMO Vault.xcodeproj/project.pbxproj';
const myProj = xcode.project(projectPath);

myProj.parse(function (err) {
    if (err) {
        console.error('Error parsing project:', err);
        process.exit(1);
    }

    const targetUUID = myProj.getFirstTarget().uuid;

    console.log('Adding BMOEQEngine.swift...');
    myProj.addSourceFile('BMO Vault/Services/BMOEQEngine.swift', null, targetUUID);

    fs.writeFileSync(projectPath, myProj.writeSync());
    console.log('Successfully updated project.pbxproj');
});
