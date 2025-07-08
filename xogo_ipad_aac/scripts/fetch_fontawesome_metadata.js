#!/usr/bin/env node

/**
 * FontAwesome Metadata Fetcher
 * 
 * This script fetches icon metadata from FontAwesome's GraphQL API
 * and generates a local JSON file for offline fuzzy search.
 * 
 * Usage: node scripts/fetch_fontawesome_metadata.js
 */

const fs = require('fs');
const path = require('path');
const https = require('https');

const FONTAWESOME_API_URL = 'https://api.fontawesome.com';
const OUTPUT_PATH = path.join(__dirname, '..', 'assets', 'icon_metadata.json');
const BATCH_SIZE = 100; // Process icons in batches to avoid API limits

// GraphQL query to search for icons (simplified approach)
const SEARCH_ICONS_QUERY = `
query SearchIcons($version: String!, $query: String!, $first: Int!) {
  search(version: $version, query: $query, first: $first) {
    id
    label
    unicode
    styles
    membership {
      free
      pro
    }
    familyStylesByLicense {
      free {
        family
        style
      }
      pro {
        family
        style
      }
    }
  }
}`;

// Query to get all releases to find valid versions
const GET_RELEASES_QUERY = `
query GetReleases {
  releases {
    version
    date
    icons {
      id
    }
  }
}`;

// Enhanced query to get detailed icon information
const DETAILED_ICON_QUERY = `
query GetIconDetails($version: String!, $iconId: String!) {
  release(version: $version) {
    icon(name: $iconId) {
      id
      label
      unicode
      styles
      aliases
      membership {
        free
        pro
      }
      familyStylesByLicense {
        free {
          family
          style
        }
        pro {
          family
          style
        }
      }
    }
  }
}`;

class FontAwesomeMetadataFetcher {
  constructor() {
    this.apiUrl = FONTAWESOME_API_URL;
    this.version = '6.6.0'; // Latest FontAwesome version
    this.allIcons = new Map();
    this.processedCount = 0;
  }

  /**
   * Makes a GraphQL request to FontAwesome API
   */
  async makeGraphQLRequest(query, variables = {}) {
    return new Promise((resolve, reject) => {
      const postData = JSON.stringify({
        query: query.trim(),
        variables
      });

      const options = {
        hostname: 'api.fontawesome.com',
        port: 443,
        path: '/',
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(postData),
          'User-Agent': 'XogoAAC-IconMetadataFetcher/1.0'
        }
      };

      const req = https.request(options, (res) => {
        let data = '';
        
        res.on('data', (chunk) => {
          data += chunk;
        });
        
        res.on('end', () => {
          try {
            const response = JSON.parse(data);
            if (response.errors) {
              reject(new Error(`GraphQL Error: ${JSON.stringify(response.errors)}`));
            } else {
              resolve(response.data);
            }
          } catch (error) {
            reject(new Error(`Failed to parse response: ${error.message}`));
          }
        });
      });

      req.on('error', (error) => {
        reject(new Error(`Request failed: ${error.message}`));
      });

      req.write(postData);
      req.end();
    });
  }

  /**
   * Fetches detailed metadata for a specific icon
   */
  async fetchIconDetails(iconId) {
    try {
      const data = await this.makeGraphQLRequest(DETAILED_ICON_QUERY, {
        version: this.version,
        iconId: iconId
      });

      if (data?.release?.icon) {
        return data.release.icon;
      }
      return null;
    } catch (error) {
      console.warn(`Failed to fetch details for icon ${iconId}:`, error.message);
      return null;
    }
  }

  /**
   * Fetches all available icons using search terms
   */
  async fetchAllIcons() {
    console.log('🔍 Fetching FontAwesome icons using search discovery...');
    
    // Common search terms to discover icons
    const searchTerms = [
      '', // Empty search to get general results
      'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', 'k', 'l', 'm',
      'n', 'o', 'p', 'q', 'r', 's', 't', 'u', 'v', 'w', 'x', 'y', 'z',
      'arrow', 'user', 'file', 'home', 'settings', 'heart', 'star',
      'food', 'animal', 'car', 'house', 'phone', 'email', 'calendar',
      'music', 'video', 'image', 'document', 'folder', 'search',
      'edit', 'delete', 'add', 'remove', 'save', 'load', 'download',
      'upload', 'share', 'like', 'comment', 'tag', 'bookmark',
      'shopping', 'cart', 'money', 'credit', 'payment', 'bank',
      'medical', 'health', 'hospital', 'medicine', 'sport', 'game',
      'weather', 'sun', 'moon', 'cloud', 'rain', 'snow', 'wind',
      'transport', 'plane', 'train', 'bus', 'bike', 'walk', 'run',
      'business', 'office', 'meeting', 'presentation', 'chart', 'graph',
      'technology', 'computer', 'mobile', 'tablet', 'internet', 'wifi',
      'social', 'facebook', 'twitter', 'instagram', 'linkedin', 'youtube',
      'education', 'school', 'book', 'learn', 'teach', 'student',
      'security', 'lock', 'key', 'shield', 'warning', 'danger', 'safe'
    ];

    let totalFetched = 0;

    for (const term of searchTerms) {
      try {
        console.log(`🔍 Searching for: "${term}"`);
        
        const data = await this.makeGraphQLRequest(SEARCH_ICONS_QUERY, {
          version: this.version,
          query: term,
          first: BATCH_SIZE
        });

        if (data?.search && Array.isArray(data.search)) {
          console.log(`✅ Found ${data.search.length} icons for "${term}"`);

          // Process each icon in the results
          for (const icon of data.search) {
            if (icon?.id && !this.allIcons.has(icon.id)) {
              // Get detailed information for each icon
              const detailedIcon = await this.fetchIconDetails(icon.id);
              if (detailedIcon) {
                this.allIcons.set(icon.id, this.processIconData(detailedIcon, term));
                totalFetched++;
                
                if (totalFetched % 100 === 0) {
                  console.log(`📊 Processed ${totalFetched} unique icons...`);
                }
              }
            }
          }
        }
        
        // Add delay to avoid overwhelming the API
        await this.delay(100);

      } catch (error) {
        console.error(`❌ Error searching for "${term}":`, error.message);
        // Continue with next search term
        continue;
      }
    }

    console.log(`🎉 Total unique icons fetched: ${totalFetched}`);
    return Array.from(this.allIcons.values());
  }

  /**
   * Processes and normalizes icon data
   */
  processIconData(icon, searchTerm = '') {
    // Extract search terms and create comprehensive keyword list
    const keywords = new Set();
    
    // Add icon ID and label
    if (icon.id) keywords.add(icon.id.toLowerCase());
    if (icon.label) keywords.add(icon.label.toLowerCase());
    
    // Add aliases
    if (icon.aliases && Array.isArray(icon.aliases)) {
      icon.aliases.forEach(alias => keywords.add(alias.toLowerCase()));
    }
    
    // Add categories
    if (icon.categories && Array.isArray(icon.categories)) {
      icon.categories.forEach(category => keywords.add(category.toLowerCase()));
    }
    
    // Add tags
    if (icon.tags && Array.isArray(icon.tags)) {
      icon.tags.forEach(tag => keywords.add(tag.toLowerCase()));
    }
    
    // Add search terms
    if (icon.search?.terms && Array.isArray(icon.search.terms)) {
      icon.search.terms.forEach(term => keywords.add(term.toLowerCase()));
    }
    
    // Add the search term that found this icon
    if (searchTerm && searchTerm.trim()) {
      keywords.add(searchTerm.toLowerCase());
    }

    // Extract styles available
    const availableStyles = [];
    if (icon.familyStylesByLicense?.free) {
      icon.familyStylesByLicense.free.forEach(fs => {
        availableStyles.push(`${fs.family}-${fs.style}`.toLowerCase());
      });
    }

    return {
      id: icon.id,
      label: icon.label || icon.id,
      unicode: icon.unicode,
      styles: icon.styles || [],
      keywords: Array.from(keywords),
      categories: icon.categories || [],
      tags: icon.tags || [],
      aliases: icon.aliases || [],
      searchTerms: icon.search?.terms || [],
      availableStyles: availableStyles,
      isFree: icon.membership?.free || false,
      isPro: icon.membership?.pro || false,
      // Add mapping to local SVG files
      localPaths: this.generateLocalPaths(icon.id, availableStyles)
    };
  }

  /**
   * Generates local SVG file paths based on FontAwesome structure
   */
  generateLocalPaths(iconId, availableStyles) {
    const paths = [];
    const styleMap = {
      'classic-solid': 'solid',
      'classic-regular': 'regular',
      'classic-light': 'light',
      'classic-thin': 'thin',
      'classic-duotone': 'duotone',
      'sharp-solid': 'sharp-solid',
      'sharp-regular': 'sharp-regular',
      'sharp-light': 'sharp-light',
      'sharp-thin': 'sharp-thin',
      'brands-normal': 'brands'
    };

    availableStyles.forEach(style => {
      const localStyle = styleMap[style];
      if (localStyle) {
        paths.push(`assets/svgs/${localStyle}/${iconId}.svg`);
      }
    });

    return paths;
  }

  /**
   * Utility function to add delay
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms));
  }

  /**
   * Saves the processed metadata to JSON file
   */
  async saveMetadata(metadata) {
    console.log('💾 Saving metadata to file...');
    
    const outputData = {
      version: this.version,
      generated: new Date().toISOString(),
      totalIcons: metadata.length,
      icons: metadata
    };

    // Ensure assets directory exists
    const assetsDir = path.dirname(OUTPUT_PATH);
    if (!fs.existsSync(assetsDir)) {
      fs.mkdirSync(assetsDir, { recursive: true });
    }

    // Write JSON file
    fs.writeFileSync(OUTPUT_PATH, JSON.stringify(outputData, null, 2), 'utf8');
    
    console.log(`✅ Metadata saved to: ${OUTPUT_PATH}`);
    console.log(`📊 Total icons: ${metadata.length}`);
    
    // Generate summary statistics
    this.generateSummary(metadata);
  }

  /**
   * Generates summary statistics
   */
  generateSummary(metadata) {
    const stats = {
      total: metadata.length,
      free: metadata.filter(icon => icon.isFree).length,
      pro: metadata.filter(icon => icon.isPro).length,
      styles: {},
      categories: new Set(),
      totalKeywords: 0
    };

    metadata.forEach(icon => {
      // Count styles
      icon.availableStyles.forEach(style => {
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
    console.log(`├── Free Icons: ${stats.free}`);
    console.log(`├── Pro Icons: ${stats.pro}`);
    console.log(`├── Categories: ${stats.categories.length}`);
    console.log(`├── Total Keywords: ${stats.totalKeywords}`);
    console.log(`└── Avg Keywords per Icon: ${(stats.totalKeywords / stats.total).toFixed(1)}`);
  }

  /**
   * Main execution function
   */
  async run() {
    try {
      console.log('🚀 Starting FontAwesome metadata fetch...');
      console.log(`📋 Target version: ${this.version}`);
      console.log(`📁 Output path: ${OUTPUT_PATH}`);
      
      const startTime = Date.now();
      
      // Fetch all icons
      const metadata = await this.fetchAllIcons();
      
      if (metadata.length === 0) {
        throw new Error('No icons were fetched');
      }
      
      // Save to file
      await this.saveMetadata(metadata);
      
      const duration = (Date.now() - startTime) / 1000;
      console.log(`⏱️  Total time: ${duration.toFixed(1)}s`);
      console.log('🎉 Metadata fetch completed successfully!');
      
    } catch (error) {
      console.error('❌ Fatal error:', error.message);
      process.exit(1);
    }
  }
}

// Run the fetcher if this script is executed directly
if (require.main === module) {
  const fetcher = new FontAwesomeMetadataFetcher();
  fetcher.run().catch(console.error);
}

module.exports = FontAwesomeMetadataFetcher;