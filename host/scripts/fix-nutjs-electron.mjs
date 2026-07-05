/**
 * Repairs the nut.js native module when it was prebuilt for a different ABI
 * than the installed Electron (error: "was compiled against a different
 * Node.js version"). Downloads the matching Electron-runtime prebuild for
 * @nut-tree-fork/libnut-win32 via prebuild-install.
 *
 * Usage: npm run fix:nutjs
 */
import { execSync } from 'node:child_process'
import { createRequire } from 'node:module'
import { existsSync } from 'node:fs'
import { dirname, join } from 'node:path'

const require = createRequire(import.meta.url)

function electronVersion() {
  const pkg = require('electron/package.json')
  return pkg.version
}

function libnutDir() {
  const candidates = [
    '@nut-tree-fork/libnut-win32/package.json',
    '@nut-tree-fork/libnut/package.json'
  ]
  for (const c of candidates) {
    try {
      return dirname(require.resolve(c))
    } catch {
      /* keep looking */
    }
  }
  return null
}

const dir = libnutDir()
if (!dir) {
  console.error('Could not locate @nut-tree-fork/libnut* under node_modules. Run `npm install` first.')
  process.exit(1)
}

const target = electronVersion()
console.log(`Fetching libnut prebuild for Electron v${target} in ${dir} …`)

try {
  execSync(`npx --yes prebuild-install --runtime electron --target ${target} --verbose`, {
    cwd: dir,
    stdio: 'inherit'
  })
  console.log('\nDone. Restart the host with `npm run dev`.')
} catch {
  console.error(
    '\nNo matching prebuild published. Building from source requires CMake + MSVC:\n' +
      `  cd "${dir}" && npx cmake-js rebuild --runtime=electron --runtime-version=${target}\n` +
      'Alternatively pin the "electron" devDependency to a version with a published prebuild.'
  )
  process.exit(1)
}

// Sanity: report whether a build output now exists.
const built = join(dir, 'build', 'Release')
console.log(existsSync(built) ? `Native binary present at ${built}` : 'Note: using package-shipped binary location.')
