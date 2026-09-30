// Rebuild the approved room geometry; pass a Three.js package directory and output directory.
import {readFile, writeFile, mkdir} from 'node:fs/promises';
import {pathToFileURL} from 'node:url';
import path from 'node:path';
const [threePath, sourcePath, outputPath] = process.argv.slice(2);
const T = await import(pathToFileURL(path.join(threePath, 'build/three.module.js')));
const {mergeGeometries} = await import(pathToFileURL(path.join(threePath, 'examples/jsm/utils/BufferGeometryUtils.js')));
const {GLTFExporter} = await import(pathToFileURL(path.join(threePath, 'examples/jsm/exporters/GLTFExporter.js')));
globalThis.FileReader = class {
  readAsArrayBuffer(blob) { blob.arrayBuffer().then(result => { this.result=result;this.onloadend?.(); }); }
  readAsDataURL(blob) { blob.arrayBuffer().then(result => { this.result=`data:${blob.type};base64,${Buffer.from(result).toString('base64')}`;this.onloadend?.(); }); }
};
const html = await readFile(sourcePath, 'utf8');
let code=html.slice(html.indexOf('const scene=new'),html.indexOf('// Readable traveler'));
code=code.slice(0,code.indexOf('const renderer='))+code.slice(code.indexOf('const camera='));
const {world,flames,sparks,portal,obstacles,fallen,ground}=new Function('T',`${code}\nreturn {world,flames,sparks,portal,obstacles,fallen,ground};`)(T);
world.updateMatrixWorld(true);
const fallenBounds=new T.Box3().setFromObject(fallen);
ground.removeFromParent();
for(const spark of sparks){spark.m.removeFromParent();}
const animated=new Set(flames.map(f=>f.m));animated.add(portal);
const batches=new Map();
world.traverse(node=>{
  if(!node.isMesh||animated.has(node)){return;}
  const key=node.material.uuid;
  if(!batches.has(key)){batches.set(key,{material:node.material,geometries:[]});}
  let g=node.geometry.index?node.geometry.toNonIndexed():node.geometry.clone();
  g.applyMatrix4(node.matrixWorld);g.computeVertexNormals();
  g.deleteAttribute('uv');g.deleteAttribute('normal');g.computeVertexNormals();
  batches.get(key).geometries.push(g);
});
const result=new T.Group();result.name='EmberCloister';
let batchIndex=0;
for(const {material,geometries} of batches.values()){
  const m=new T.Mesh(mergeGeometries(geometries),material);m.name=`MasonryAndProps${batchIndex++}`;result.add(m);
}
portal.removeFromParent();portal.name='CloisterPortal';portal.material=new T.MeshStandardMaterial({color:'#20796e',side:T.DoubleSide});result.add(portal);
flames.forEach((flame,i)=>{flame.m.removeFromParent();flame.m.name=`BrazierFlame${i}`;result.add(flame.m);});
result.updateMatrixWorld(true);
await mkdir(outputPath,{recursive:true});
const bytes=await new GLTFExporter().parseAsync(result,{binary:true,onlyVisible:true});
await writeFile(path.join(outputPath,'ember_cloister.glb'),Buffer.from(bytes));
await writeFile(path.join(outputPath,'room-layout.json'),JSON.stringify({
  scale:1.2,floor:.23,obstacles,fallen:[fallenBounds.min.x,fallenBounds.min.z,fallenBounds.max.x-fallenBounds.min.x,fallenBounds.max.z-fallenBounds.min.z],
  flames:flames.map((f,i)=>({name:`BrazierFlame${i}`,phase:f.phase})),braziers:[[-.05,-3.6],[3.5,-3.6],[-4.8,2]],
},null,2));
console.log(`Exported ${batchIndex} static batches, portal and ${flames.length} flames; ${bytes.byteLength} bytes.`);
