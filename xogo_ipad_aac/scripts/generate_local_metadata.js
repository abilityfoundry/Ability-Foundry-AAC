#!/usr/bin/env node

/**
 * Local Icon Metadata Generator
 * 
 * This script generates icon metadata from local SVG files when
 * the FontAwesome API is not available or as a fallback.
 * 
 * Usage: node scripts/generate_local_metadata.js
 */

const fs = require('fs');
const path = require('path');

const ASSETS_PATH = path.join(__dirname, '..', 'assets', 'svgs');
const OUTPUT_PATH = path.join(__dirname, '..', 'assets', 'icon_metadata.json');

// Keyword mappings for semantic search
const KEYWORD_MAPPINGS = {
  // Food & Drinks
  'apple': ['fruit', 'food', 'healthy', 'sweet', 'red', 'green'],
  'banana': ['fruit', 'food', 'healthy', 'yellow', 'tropical'],
  'pear': ['fruit', 'food', 'healthy', 'green'],
  'grapes': ['fruit', 'food', 'healthy', 'purple', 'wine'],
  'avocado': ['fruit', 'food', 'healthy', 'green'],
  'lemon': ['fruit', 'food', 'citrus', 'yellow', 'sour'],
  'orange': ['fruit', 'food', 'citrus', 'orange', 'sweet'],
  'peach': ['fruit', 'food', 'sweet', 'orange', 'pink'],
  'strawberry': ['fruit', 'food', 'sweet', 'red', 'berry'],
  'cherries': ['fruit', 'food', 'sweet', 'red', 'cherry'],
  'coconut': ['fruit', 'food', 'tropical', 'brown', 'milk'],
  'pineapple': ['fruit', 'food', 'tropical', 'yellow', 'sweet'],
  'kiwi-fruit': ['fruit', 'food', 'green', 'brown', 'kiwi'],
  'watermelon': ['fruit', 'food', 'sweet', 'green', 'red', 'summer'],
  'melon': ['fruit', 'food', 'sweet', 'orange', 'cantaloupe'],
  'mango': ['fruit', 'food', 'tropical', 'orange', 'sweet'],
  'burger': ['food', 'fast', 'meat', 'bun', 'restaurant'],
  'pizza': ['food', 'italian', 'cheese', 'restaurant'],
  'hotdog': ['food', 'fast', 'meat', 'sausage'],
  'sandwich': ['food', 'bread', 'lunch', 'meat'],
  'cheese': ['food', 'dairy', 'yellow', 'protein'],
  'bread': ['food', 'carbs', 'wheat', 'bakery'],
  'coffee': ['drink', 'hot', 'caffeine', 'morning', 'brown'],
  'tea': ['drink', 'hot', 'leaf', 'green'],
  'beer': ['drink', 'alcohol', 'cold', 'mug'],
  'wine': ['drink', 'alcohol', 'grape', 'red', 'white'],
  
  // Animals
  'cat': ['animal', 'pet', 'feline', 'cute', 'whiskers'],
  'dog': ['animal', 'pet', 'canine', 'loyal', 'bark'],
  'bird': ['animal', 'fly', 'wings', 'feathers', 'tweet'],
  'fish': ['animal', 'water', 'swim', 'scales'],
  'horse': ['animal', 'mammal', 'ride', 'gallop'],
  'cow': ['animal', 'farm', 'milk', 'moo'],
  'pig': ['animal', 'farm', 'pink', 'oink'],
  'sheep': ['animal', 'farm', 'wool', 'baa'],
  'elephant': ['animal', 'large', 'trunk', 'gray'],
  'lion': ['animal', 'wild', 'king', 'mane', 'roar'],
  'tiger': ['animal', 'wild', 'stripes', 'orange'],
  'bear': ['animal', 'wild', 'brown', 'hibernation'],
  'rabbit': ['animal', 'bunny', 'hop', 'ears'],
  'mouse': ['animal', 'small', 'cheese', 'squeak'],
  'butterfly': ['insect', 'colorful', 'wings', 'metamorphosis'],
  'bee': ['insect', 'honey', 'buzz', 'yellow', 'black'],
  'spider': ['insect', 'web', 'eight', 'legs'],
  
  // Transportation
  'car': ['transport', 'vehicle', 'drive', 'road', 'automobile'],
  'bus': ['transport', 'public', 'vehicle', 'passengers'],
  'train': ['transport', 'railway', 'locomotive', 'tracks'],
  'plane': ['transport', 'airplane', 'fly', 'travel', 'sky'],
  'bicycle': ['transport', 'bike', 'pedal', 'two', 'wheels'],
  'motorcycle': ['transport', 'bike', 'motor', 'fast'],
  'truck': ['transport', 'large', 'cargo', 'delivery'],
  'ship': ['transport', 'boat', 'water', 'ocean', 'sail'],
  'rocket': ['transport', 'space', 'launch', 'astronaut'],
  
  // Technology
  'computer': ['technology', 'pc', 'screen', 'keyboard'],
  'laptop': ['technology', 'portable', 'computer', 'mobile'],
  'phone': ['technology', 'mobile', 'call', 'communication'],
  'tablet': ['technology', 'touch', 'screen', 'portable'],
  'camera': ['technology', 'photo', 'picture', 'lens'],
  'tv': ['technology', 'television', 'screen', 'entertainment'],
  'radio': ['technology', 'music', 'sound', 'antenna'],
  'headphones': ['technology', 'audio', 'music', 'listen'],
  'microphone': ['technology', 'audio', 'record', 'speak'],
  'keyboard': ['technology', 'computer', 'type', 'keys'],
  'mouse': ['technology', 'computer', 'click', 'pointer'],
  'wifi': ['technology', 'internet', 'wireless', 'connection'],
  'bluetooth': ['technology', 'wireless', 'connection', 'audio'],
  
  // UI & Navigation
  'home': ['house', 'start', 'main', 'beginning'],
  'user': ['person', 'account', 'profile', 'individual'],
  'settings': ['config', 'options', 'preferences', 'gear'],
  'search': ['find', 'look', 'magnify', 'glass'],
  'heart': ['love', 'like', 'favorite', 'romance'],
  'star': ['favorite', 'rating', 'excellent', 'best'],
  'arrow': ['direction', 'point', 'navigate', 'move'],
  'plus': ['add', 'create', 'new', 'increase'],
  'minus': ['remove', 'delete', 'decrease', 'subtract'],
  'check': ['correct', 'done', 'complete', 'yes'],
  'times': ['close', 'delete', 'cancel', 'no'],
  'edit': ['modify', 'change', 'update', 'pencil'],
  'trash': ['delete', 'remove', 'garbage', 'bin'],
  'save': ['store', 'keep', 'disk', 'floppy'],
  'download': ['get', 'save', 'arrow', 'down'],
  'upload': ['send', 'post', 'arrow', 'up'],
  'share': ['send', 'distribute', 'social', 'network'],
  'print': ['paper', 'printer', 'document', 'output'],
  'copy': ['duplicate', 'clone', 'same'],
  'cut': ['scissors', 'remove', 'move'],
  'paste': ['insert', 'add', 'clipboard'],
  
  // Business & Office
  'briefcase': ['business', 'work', 'office', 'professional'],
  'building': ['office', 'work', 'company', 'corporate'],
  'chart': ['graph', 'data', 'statistics', 'business'],
  'calendar': ['date', 'time', 'schedule', 'appointment'],
  'clock': ['time', 'hour', 'minute', 'watch'],
  'envelope': ['email', 'mail', 'message', 'letter'],
  'phone': ['call', 'telephone', 'communication', 'contact'],
  'fax': ['document', 'send', 'communication', 'paper'],
  
  // Weather & Nature
  'sun': ['weather', 'sunny', 'bright', 'hot', 'day'],
  'moon': ['weather', 'night', 'dark', 'lunar'],
  'cloud': ['weather', 'sky', 'overcast', 'fluffy'],
  'rain': ['weather', 'water', 'drops', 'wet'],
  'snow': ['weather', 'cold', 'winter', 'white'],
  'wind': ['weather', 'breeze', 'air', 'movement'],
  'tree': ['nature', 'plant', 'green', 'leaves'],
  'flower': ['nature', 'plant', 'colorful', 'beautiful'],
  'leaf': ['nature', 'plant', 'green', 'autumn'],
  
  // Medical & Health
  'hospital': ['medical', 'health', 'doctor', 'care'],
  'doctor': ['medical', 'health', 'physician', 'care'],
  'medicine': ['medical', 'health', 'pill', 'drug'],
  'heart': ['medical', 'health', 'organ', 'life'],
  'brain': ['medical', 'health', 'mind', 'think'],
  'tooth': ['medical', 'dental', 'mouth', 'bite'],
  
  // Sports & Recreation
  'football': ['sport', 'game', 'ball', 'team'],
  'basketball': ['sport', 'game', 'ball', 'hoop'],
  'baseball': ['sport', 'game', 'ball', 'bat'],
  'tennis': ['sport', 'game', 'ball', 'racket'],
  'soccer': ['sport', 'game', 'ball', 'kick'],
  'golf': ['sport', 'game', 'ball', 'club'],
  'swimming': ['sport', 'water', 'pool', 'stroke'],
  'running': ['sport', 'exercise', 'fast', 'marathon'],
  'cycling': ['sport', 'bike', 'exercise', 'pedal'],
  
  // Music & Entertainment
  'music': ['sound', 'audio', 'song', 'melody'],
  'guitar': ['music', 'instrument', 'strings', 'play'],
  'piano': ['music', 'instrument', 'keys', 'play'],
  'drum': ['music', 'instrument', 'beat', 'rhythm'],
  'microphone': ['music', 'audio', 'sing', 'record'],
  'headphones': ['music', 'audio', 'listen', 'sound'],
  'video': ['movie', 'film', 'watch', 'entertainment'],
  'camera': ['photo', 'picture', 'capture', 'lens'],
  'game': ['play', 'fun', 'entertainment', 'controller'],
  
  // Shapes & Symbols
  'circle': ['shape', 'round', 'geometry'],
  'square': ['shape', 'four', 'sides', 'geometry'],
  'triangle': ['shape', 'three', 'sides', 'geometry'],
  'diamond': ['shape', 'precious', 'gem', 'sparkle'],
  'rectangle': ['shape', 'four', 'sides', 'geometry'],
  'oval': ['shape', 'ellipse', 'geometry'],
  
  // Colors (when part of icon names)
  'red': ['color', 'crimson', 'scarlet', 'stop'],
  'blue': ['color', 'azure', 'sky', 'water'],
  'green': ['color', 'nature', 'go', 'grass'],
  'yellow': ['color', 'bright', 'sun', 'caution'],
  'orange': ['color', 'bright', 'warm', 'autumn'],
  'purple': ['color', 'violet', 'royal', 'luxury'],
  'pink': ['color', 'soft', 'gentle', 'feminine'],
  'brown': ['color', 'earth', 'wood', 'natural'],
  'black': ['color', 'dark', 'night', 'elegant'],
  'white': ['color', 'light', 'pure', 'clean'],
  'gray': ['color', 'neutral', 'stone', 'metal'],
  'grey': ['color', 'neutral', 'stone', 'metal'],
};

// Category mappings based on icon patterns
const CATEGORY_MAPPINGS = {
  'food': ['apple', 'banana', 'burger', 'pizza', 'coffee', 'bread', 'cheese'],
  'animal': ['cat', 'dog', 'bird', 'fish', 'elephant', 'lion'],
  'transport': ['car', 'bus', 'train', 'plane', 'bicycle', 'ship'],
  'technology': ['computer', 'phone', 'camera', 'wifi', 'bluetooth'],
  'ui': ['home', 'user', 'settings', 'search', 'heart', 'star'],
  'business': ['briefcase', 'building', 'chart', 'calendar'],
  'weather': ['sun', 'moon', 'cloud', 'rain', 'snow'],
  'medical': ['hospital', 'doctor', 'medicine', 'heart'],
  'sport': ['football', 'basketball', 'tennis', 'golf'],
  'music': ['guitar', 'piano', 'microphone', 'headphones'],
  'shape': ['circle', 'square', 'triangle', 'diamond'],
  'color': ['red', 'blue', 'green', 'yellow']
};

class LocalMetadataGenerator {
  constructor() {
    this.assetsPath = ASSETS_PATH;
    this.outputPath = OUTPUT_PATH;
    this.iconCount = 0;
  }

  /**
   * Scans the assets directory for SVG files
   */
  scanSVGFiles() {
    console.log('🔍 Scanning local SVG files...');
    const icons = [];

    try {
      const styleDirs = fs.readdirSync(this.assetsPath, { withFileTypes: true })
        .filter(dirent => dirent.isDirectory())
        .map(dirent => dirent.name);

      console.log(`📁 Found style directories: ${styleDirs.join(', ')}`);

      for (const styleDir of styleDirs) {
        const stylePath = path.join(this.assetsPath, styleDir);
        
        try {
          const svgFiles = fs.readdirSync(stylePath)
            .filter(file => file.endsWith('.svg'))
            .map(file => file.replace('.svg', ''));

          console.log(`📊 ${styleDir}: ${svgFiles.length} icons`);

          for (const iconName of svgFiles) {
            const existing = icons.find(icon => icon.id === iconName);
            if (existing) {
              // Add style to existing icon
              existing.styles.push(styleDir);
              existing.availableStyles.push(`classic-${styleDir === 'brands' ? 'normal' : styleDir}`);
              existing.localPaths.push(`assets/svgs/${styleDir}/${iconName}.svg`);
            } else {
              // Create new icon entry
              const iconData = this.generateIconMetadata(iconName, styleDir);
              icons.push(iconData);
              this.iconCount++;
            }
          }
        } catch (error) {
          console.warn(`⚠️  Could not read style directory ${styleDir}:`, error.message);
        }
      }

    } catch (error) {
      throw new Error(`Failed to scan SVG files: ${error.message}`);
    }

    console.log(`✅ Scanned ${this.iconCount} unique icons`);
    return icons;
  }

  /**
   * Generates metadata for a single icon
   */
  generateIconMetadata(iconName, style) {
    const keywords = new Set();
    const categories = new Set();
    
    // Add icon name and variants
    keywords.add(iconName);
    
    // Split icon name by hyphens and add parts
    const nameParts = iconName.split('-');
    nameParts.forEach(part => {
      if (part.length > 1) { // Skip single letters
        keywords.add(part);
      }
    });

    // Add mapped keywords
    for (const [key, mappedKeywords] of Object.entries(KEYWORD_MAPPINGS)) {
      if (iconName.includes(key) || nameParts.includes(key)) {
        mappedKeywords.forEach(keyword => keywords.add(keyword));
      }
    }

    // Add categories
    for (const [category, iconPatterns] of Object.entries(CATEGORY_MAPPINGS)) {
      const matches = iconPatterns.some(pattern => 
        iconName.includes(pattern) || nameParts.includes(pattern)
      );
      if (matches) {
        categories.add(category);
      }
    }

    // Generate label from icon name
    const label = nameParts
      .map(part => part.charAt(0).toUpperCase() + part.slice(1))
      .join(' ');

    // Determine if free (most FontAwesome icons are free)
    const isFree = !style.includes('pro') && !style.includes('duotone');

    return {
      id: iconName,
      label: label,
      unicode: null, // Not available from local files
      styles: [style],
      keywords: Array.from(keywords),
      categories: Array.from(categories),
      tags: Array.from(keywords), // Use keywords as tags
      aliases: [], // Could be enhanced later
      searchTerms: Array.from(keywords),
      availableStyles: [`classic-${style === 'brands' ? 'normal' : style}`],
      localPaths: [`assets/svgs/${style}/${iconName}.svg`],
      isFree: isFree,
      isPro: !isFree
    };
  }

  /**
   * Saves the metadata to JSON file
   */
  saveMetadata(icons) {
    console.log('💾 Saving metadata to file...');
    
    const metadata = {
      version: '6.6.0-local',
      generated: new Date().toISOString(),
      totalIcons: icons.length,
      source: 'local-svg-scan',
      icons: icons
    };

    // Ensure assets directory exists
    const assetsDir = path.dirname(this.outputPath);
    if (!fs.existsSync(assetsDir)) {
      fs.mkdirSync(assetsDir, { recursive: true });
    }

    // Write JSON file
    fs.writeFileSync(this.outputPath, JSON.stringify(metadata, null, 2), 'utf8');
    
    console.log(`✅ Metadata saved to: ${this.outputPath}`);
    console.log(`📊 Total icons: ${icons.length}`);
    
    this.generateSummary(icons);
  }

  /**
   * Generates summary statistics
   */
  generateSummary(icons) {
    const stats = {
      total: icons.length,
      styles: {},
      categories: new Set(),
      totalKeywords: 0
    };

    icons.forEach(icon => {
      // Count styles
      icon.styles.forEach(style => {
        stats.styles[style] = (stats.styles[style] || 0) + 1;
      });
      
      // Collect categories
      icon.categories.forEach(cat => stats.categories.add(cat));
      
      // Count keywords
      stats.totalKeywords += icon.keywords.length;
    });

    stats.categories = Array.from(stats.categories);
    
    console.log('\n📈 Summary Statistics:');
    console.log(`├── Total Icons: ${stats.total}`);
    console.log(`├── Styles: ${Object.keys(stats.styles).join(', ')}`);
    console.log(`├── Categories: ${stats.categories.length} (${stats.categories.slice(0, 5).join(', ')}...)`);
    console.log(`├── Total Keywords: ${stats.totalKeywords}`);
    console.log(`└── Avg Keywords per Icon: ${(stats.totalKeywords / stats.total).toFixed(1)}`);
  }

  /**
   * Main execution function
   */
  async run() {
    try {
      console.log('🚀 Starting local metadata generation...');
      console.log(`📁 Assets path: ${this.assetsPath}`);
      console.log(`📁 Output path: ${this.outputPath}`);
      
      const startTime = Date.now();
      
      // Check if assets directory exists
      if (!fs.existsSync(this.assetsPath)) {
        throw new Error(`Assets directory not found: ${this.assetsPath}`);
      }
      
      // Scan SVG files
      const icons = this.scanSVGFiles();
      
      if (icons.length === 0) {
        throw new Error('No SVG files found');
      }
      
      // Save to file
      this.saveMetadata(icons);
      
      const duration = (Date.now() - startTime) / 1000;
      console.log(`⏱️  Total time: ${duration.toFixed(1)}s`);
      console.log('🎉 Local metadata generation completed successfully!');
      
    } catch (error) {
      console.error('❌ Fatal error:', error.message);
      process.exit(1);
    }
  }
}

// Run the generator if this script is executed directly
if (require.main === module) {
  const generator = new LocalMetadataGenerator();
  generator.run().catch(console.error);
}

module.exports = LocalMetadataGenerator;