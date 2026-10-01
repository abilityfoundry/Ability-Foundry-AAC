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
const FONTAWESOME_CDN_URL = 'https://cdn.jsdelivr.net/npm/@fortawesome/fontawesome-free';
const OUTPUT_PATH = path.join(__dirname, '..', 'assets', 'icon_metadata.json');
const SVGS_BASE_PATH = path.join(__dirname, '..', 'assets', 'svgs');
const BATCH_SIZE = 100; // Process icons in batches to avoid API limits
const CONCURRENT_DOWNLOADS = 5; // Limit concurrent SVG downloads
const MAX_RETRIES = 3; // Maximum retries for failed downloads
const RETRY_DELAY = 1000; // Delay between retries in milliseconds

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
    this.cdnUrl = FONTAWESOME_CDN_URL;
    this.version = '6.6.0'; // Latest FontAwesome version
    this.allIcons = new Map();
    this.processedCount = 0;
    this.downloadStats = {
      attempted: 0,
      successful: 0,
      failed: 0,
      skipped: 0
    };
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
          'User-Agent': 'AbilityFoundryAAC-IconMetadataFetcher/1.0'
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
                const processedIcon = this.processIconData(detailedIcon, term);
                this.allIcons.set(icon.id, processedIcon);
                
                // Download SVG files for this icon
                console.log(`📥 Downloading SVGs for ${icon.id}...`);
                await this.downloadIconSVGs(processedIcon);
                
                totalFetched++;
                
                if (totalFetched % 50 === 0) {
                  console.log(`📊 Processed ${totalFetched} unique icons...`);
                  console.log(`📥 Download stats: ${this.downloadStats.successful}/${this.downloadStats.attempted} successful`);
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
    console.log(`📥 Final download stats: ${this.downloadStats.successful}/${this.downloadStats.attempted} SVGs downloaded successfully`);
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
   * Downloads SVG content from FontAwesome CDN
   */
  async downloadSVG(iconId, style) {
    return new Promise((resolve, reject) => {
      const styleMap = {
        'classic-solid': 'solid',
        'classic-regular': 'regular',
        'classic-light': 'regular', // Light falls back to regular for free icons
        'brands-normal': 'brands'
      };

      const cdnStyle = styleMap[style];
      if (!cdnStyle) {
        reject(new Error(`Unsupported style: ${style}`));
        return;
      }

      const svgUrl = `${this.cdnUrl}@${this.version}/svgs/${cdnStyle}/${iconId}.svg`;
      
      const options = {
        hostname: 'cdn.jsdelivr.net',
        port: 443,
        path: `/npm/@fortawesome/fontawesome-free@${this.version}/svgs/${cdnStyle}/${iconId}.svg`,
        method: 'GET',
        headers: {
          'User-Agent': 'AbilityFoundryAAC-IconMetadataFetcher/1.0'
        },
        timeout: 10000
      };

      const req = https.request(options, (res) => {
        let data = '';

        if (res.statusCode === 404) {
          reject(new Error(`SVG not found: ${svgUrl}`));
          return;
        }

        if (res.statusCode !== 200) {
          reject(new Error(`HTTP ${res.statusCode}: ${svgUrl}`));
          return;
        }

        res.on('data', (chunk) => {
          data += chunk;
        });

        res.on('end', () => {
          resolve(data);
        });
      });

      req.on('error', (error) => {
        reject(new Error(`Request failed for ${svgUrl}: ${error.message}`));
      });

      req.on('timeout', () => {
        req.destroy();
        reject(new Error(`Timeout downloading ${svgUrl}`));
      });

      req.end();
    });
  }

  /**
   * Saves SVG content to local file system
   */
  async saveSVG(iconId, style, svgContent) {
    const styleMap = {
      'classic-solid': 'solid',
      'classic-regular': 'regular',
      'classic-light': 'regular',
      'brands-normal': 'brands'
    };

    const localStyle = styleMap[style];
    if (!localStyle) return false;

    const styleDir = path.join(SVGS_BASE_PATH, localStyle);
    const svgPath = path.join(styleDir, `${iconId}.svg`);

    // Ensure directory exists
    if (!fs.existsSync(styleDir)) {
      fs.mkdirSync(styleDir, { recursive: true });
    }

    try {
      fs.writeFileSync(svgPath, svgContent, 'utf8');
      return true;
    } catch (error) {
      console.warn(`Failed to save SVG ${svgPath}:`, error.message);
      return false;
    }
  }

  /**
   * Downloads all SVG files for an icon across available styles
   */
  async downloadIconSVGs(icon) {
    const downloadPromises = [];
    let successCount = 0;

    for (const style of icon.availableStyles) {
      if (downloadPromises.length >= CONCURRENT_DOWNLOADS) {
        // Wait for some downloads to complete before starting more
        await Promise.allSettled(downloadPromises.splice(0, CONCURRENT_DOWNLOADS));
      }

      const promise = this.downloadAndSaveSVG(icon.id, style)
        .then(success => {
          if (success) successCount++;
          return success;
        })
        .catch(error => {
          console.warn(`Failed to download ${icon.id} (${style}):`, error.message);
          return false;
        });

      downloadPromises.push(promise);
    }

    // Wait for remaining downloads
    await Promise.allSettled(downloadPromises);
    return successCount > 0;
  }

  /**
   * Downloads and saves a single SVG file with retry logic
   */
  async downloadAndSaveSVG(iconId, style, retryCount = 0) {
    try {
      this.downloadStats.attempted++;
      
      const svgContent = await this.downloadSVG(iconId, style);
      const saved = await this.saveSVG(iconId, style, svgContent);
      
      if (saved) {
        this.downloadStats.successful++;
        return true;
      } else {
        this.downloadStats.failed++;
        return false;
      }
    } catch (error) {
      // Retry logic for network failures
      if (retryCount < MAX_RETRIES && this.isRetryableError(error)) {
        console.warn(`⚠️ Retry ${retryCount + 1}/${MAX_RETRIES} for ${iconId} (${style}): ${error.message}`);
        await this.delay(RETRY_DELAY * (retryCount + 1)); // Exponential backoff
        return this.downloadAndSaveSVG(iconId, style, retryCount + 1);
      }
      
      this.downloadStats.failed++;
      
      // Log error but don't throw to allow batch processing to continue
      console.error(`❌ Failed to download ${iconId} (${style}) after ${retryCount + 1} attempts: ${error.message}`);
      return false;
    }
  }

  /**
   * Determines if an error is worth retrying
   */
  isRetryableError(error) {
    const retryablePatterns = [
      'timeout',
      'ECONNRESET',
      'ENOTFOUND',
      'ECONNREFUSED',
      'socket hang up',
      'HTTP 5'  // Server errors (500, 502, 503, etc.)
    ];
    
    const errorMessage = error.message.toLowerCase();
    return retryablePatterns.some(pattern => errorMessage.includes(pattern.toLowerCase()));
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